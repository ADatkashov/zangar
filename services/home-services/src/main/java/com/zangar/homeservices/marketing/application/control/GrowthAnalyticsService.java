package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.MarketingEventService;
import com.zangar.homeservices.marketing.application.ReportingWindow;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.ActiveCustomers;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.CitySupplyDemand;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Cohort;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.CohortMonth;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Funnel;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Funnels;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Payments;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.RepeatRate;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Retention;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Revenue;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Scope;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.ServiceValue;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Step;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.Summary;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.SupplyDemand;
import com.zangar.homeservices.marketing.application.control.AnalyticsModels.TimeToFirstOrder;
import com.zangar.homeservices.marketing.application.control.OverviewModels.Unavailable;
import com.zangar.homeservices.marketing.domain.MarketingEvents;
import com.zangar.homeservices.marketing.domain.SmallGroups;
import com.zangar.homeservices.marketing.infrastructure.CustomerAnalyticsRepository;
import com.zangar.homeservices.marketing.infrastructure.FunnelRepository;
import com.zangar.homeservices.marketing.infrastructure.FunnelRepository.StepCount;
import com.zangar.homeservices.marketing.infrastructure.MoneyAnalyticsRepository;
import com.zangar.homeservices.marketing.infrastructure.MoneyAnalyticsRepository.PaymentRow;

/**
 * Growth analytics for Control (docs/marketing/ANALYTICS.md). Every number comes from stored first-party data; what cannot
 * be computed is listed as unavailable with its reason, and figures about fewer than {@link SmallGroups#MINIMUM} people
 * are withheld.
 */
@Service
public class GrowthAnalyticsService {
    private static final ZoneId ALMATY = WireTime.ZONE;
    private static final List<String> APP_STEPS = List.of("app_open", "service_viewed", "booking_started");
    private static final List<String> START_EVENTS = List.of("app_open", "registration_completed", "login_completed");

    private final FunnelRepository funnels;
    private final CustomerAnalyticsRepository customers;
    private final MoneyAnalyticsRepository money;
    private final MarketingEventService events;

    GrowthAnalyticsService(FunnelRepository funnels, CustomerAnalyticsRepository customers, MoneyAnalyticsRepository money,
                           MarketingEventService events) {
        this.funnels = funnels;
        this.customers = customers;
        this.money = money;
        this.events = events;
    }

    @Transactional(readOnly = true)
    public Funnels funnels(OffsetDateTime from, OffsetDateTime to, String city) {
        ReportingWindow w = ReportingWindow.of(from, to);
        requireCity(city);
        Map<String, StepCount> app = funnels.appSteps(w.from(), w.to(), city, APP_STEPS).stream()
                .collect(Collectors.toMap(StepCount::key, Function.identity()));
        List<Unavailable> unavailable = new ArrayList<>();
        List<Step> appSteps = new ArrayList<>();
        for (String name : APP_STEPS) {
            StepCount c = app.get(name);
            if (c == null) {
                unavailable.add(new Unavailable(name, "No " + name + " events are recorded in the period; the apps may not report it yet"));
            } else {
                appSteps.add(new Step(name, SmallGroups.guard(c.records(), c.people()), SmallGroups.count(c.people())));
            }
        }
        List<Funnel> out = List.of(
                new Funnel("client_app", appSteps),
                new Funnel("client_orders", funnels.orderFunnel(w.from(), w.to(), city).stream()
                        .map(c -> new Step(c.key(), SmallGroups.guard(c.records(), c.people()), SmallGroups.count(c.people()))).toList()),
                new Funnel("business_applications", entities(funnels.applicationFunnel(w.from(), w.to(), city))),
                new Funnel("business_companies", entities(funnels.partnerFunnel(w.from(), w.to(), city))),
                new Funnel("pro", entities(funnels.specialistFunnel(w.from(), w.to(), city))));
        return new Funnels(scope(w, city, Map.of(
                "client_app", "Distinct app users per client-reported event; steps are independent counts, not a strict sequence",
                "client_orders", "Orders created in the period and how far each has got; paid = completed with a successful payment",
                "business_applications", "Onboarding applications started in the period",
                "business_companies", "Companies created in the period",
                "pro", "Specialists added in the period")), out, unavailable);
    }

    /** Companies, applications and specialists are people too (sole traders): the same threshold applies. */
    private static List<Step> entities(List<StepCount> counts) {
        return counts.stream().map(c -> new Step(c.key(), SmallGroups.count(c.records()), null)).toList();
    }

    @Transactional(readOnly = true)
    public Retention retention(String city, int months) {
        requireCity(city);
        if (months < 1 || months > 12) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "months must be 1 to 12");
        }
        LocalDate current = LocalDate.now(ALMATY).withDayOfMonth(1);
        LocalDate first = current.minusMonths(months - 1L);
        var cells = customers.cohorts(first, city);
        List<Cohort> cohorts = new ArrayList<>();
        for (LocalDate month = first; !month.isAfter(current); month = month.plusMonths(1)) {
            LocalDate m = month;
            Map<Integer, Long> byOffset = cells.stream().filter(c -> c.cohort().equals(m))
                    .collect(Collectors.toMap(CustomerAnalyticsRepository.CohortCell::offset, CustomerAnalyticsRepository.CohortCell::customers));
            long size = byOffset.getOrDefault(0, 0L);
            if (size == 0) continue;
            List<CohortMonth> row = new ArrayList<>();
            if (!SmallGroups.small(size)) {
                for (int i = 1; i <= ChronoUnit.MONTHS.between(m, current); i++) {
                    long n = byOffset.getOrDefault(i, 0L);
                    row.add(new CohortMonth(i, SmallGroups.part(n, size), SmallGroups.shareBps(n, size)));
                }
            }
            cohorts.add(new Cohort(m.toString().substring(0, 7), SmallGroups.count(size), row));
        }
        String fromText = first.atStartOfDay(ALMATY).toOffsetDateTime().toString();
        return new Retention(new Scope(fromText, OffsetDateTime.now().toString(), city, SmallGroups.MINIMUM, Map.of(
                "cohort", "Customers by the month (Asia/Almaty) of their first completed order",
                "retention", "Share of the cohort with a completed order N months later")), cohorts);
    }

    @Transactional(readOnly = true)
    public Summary summary(OffsetDateTime from, OffsetDateTime to, String city) {
        ReportingWindow w = ReportingWindow.of(from, to);
        requireCity(city);
        List<Unavailable> unavailable = new ArrayList<>();
        var r = customers.repeat(w.from(), w.to(), city);
        RepeatRate repeat = new RepeatRate(SmallGroups.count(r.customers()), SmallGroups.part(r.repeating(), r.customers()),
                SmallGroups.shareBps(r.repeating(), r.customers()));

        var first = customers.timeToFirstOrder(w.from(), w.to(), city, START_EVENTS, events.subjectSalt());
        if (first.customers() == 0) {
            unavailable.add(new Unavailable("timeToFirstOrder",
                    "No first order in the period has an earlier sign-up or app event; registration time is not recorded otherwise"));
        }
        TimeToFirstOrder time = new TimeToFirstOrder(SmallGroups.count(first.customers()),
                first.customers() < SmallGroups.MINIMUM ? null : first.medianHours());

        List<String> appEvents = MarketingEvents.all().stream().filter(d -> MarketingEvents.clientReportable(d.name()))
                .map(MarketingEvents.Definition::name).toList();
        String salt = events.subjectSalt();
        LocalDate day = w.to().minusNanos(1_000).atZoneSameInstant(ALMATY).toLocalDate();
        ActiveCustomers active = new ActiveCustomers(day.toString(),
                SmallGroups.count(customers.activeCustomers(day.atStartOfDay(ALMATY).toOffsetDateTime(), w.to(), city, appEvents, salt)),
                SmallGroups.count(customers.activeCustomers(day.minusDays(6).atStartOfDay(ALMATY).toOffsetDateTime(), w.to(), city, appEvents, salt)),
                SmallGroups.count(customers.activeCustomers(day.minusDays(29).atStartOfDay(ALMATY).toOffsetDateTime(), w.to(), city, appEvents, salt)));

        long[] banner = customers.bannerEvents(w.from(), w.to(), city);
        Long ctr = banner[0] >= SmallGroups.MINIMUM ? banner[1] * 10_000 / banner[0] : null;
        if (ctr == null) {
            unavailable.add(new Unavailable("ctr", "Too few banner impressions are recorded in the period"));
        }
        unavailable.add(new Unavailable("cac", "No acquisition spend is recorded (no paid-ads spend ingestion)"));
        unavailable.add(new Unavailable("cpa", "No acquisition spend is recorded (no paid-ads spend ingestion)"));
        unavailable.add(new Unavailable("roas", "No advertising spend or attributable platform revenue is recorded"));
        unavailable.add(new Unavailable("cpi", "Installs and install spend are not tracked"));
        unavailable.add(new Unavailable("ltv", "Platform revenue per customer is not earned (direct payment mode) and no margin data exists"));

        return new Summary(scope(w, city, Map.of(
                "repeatRate", "Customers with a completed order in the period who have two or more completed orders up to its end",
                "timeToFirstOrder", "Median hours from the first sign-up or app event to the first order, for first orders in the period",
                "activeCustomers", "Distinct customers who acted on an order or had an app-reported event: on the last day of the period (daily), its last 7 days (weekly) and 30 days (monthly)",
                "bannerCtr", "Banner clicks divided by banner impressions, in basis points; the only click-through rate recorded")),
                repeat, time, active, ctr, unavailable);
    }

    @Transactional(readOnly = true)
    public Revenue revenue(OffsetDateTime from, OffsetDateTime to, String city) {
        ReportingWindow w = ReportingWindow.of(from, to);
        requireCity(city);
        var stated = money.serviceValue(w.from(), w.to(), city, null, false);
        var completed = money.serviceValue(w.from(), w.to(), city, null, true);
        List<PaymentRow> rows = money.payments(w.from(), w.to(), city, null);
        PaymentRow total = rows.stream().filter(p -> "all".equals(p.mode())).findFirst()
                .orElse(new PaymentRow("all", 0, 0, 0, 0, 0));
        List<PaymentRow> modes = rows.stream().filter(p -> !"all".equals(p.mode())).toList();
        // One withheld mode could be derived from the total and the others, so then the whole split is withheld.
        boolean split = modes.stream().noneMatch(p -> SmallGroups.small(p.customers()));
        return new Revenue(scope(w, city, Map.of(
                "statedServiceValue", "Agreed value of orders created in the period and not cancelled; not money received and not revenue",
                "completedServiceValue", "The same for completed orders only",
                "confirmedPayments", "Payments recorded as successful in the period; direct payments are business statements, paid outside ZANGAR",
                "platformRevenue", "Commission recorded on those payments, before refund adjustments; 0 in direct payment mode")),
                value(stated), value(completed), payments(total),
                split ? modes.stream().map(GrowthAnalyticsService::payments).toList() : List.of(),
                SmallGroups.guard(total.commissionTenge(), total.customers()));
    }

    private static ServiceValue value(MoneyAnalyticsRepository.Value v) {
        return new ServiceValue(SmallGroups.guard(v.orders(), v.customers()), SmallGroups.guard(v.orders() - v.priced(), v.customers()),
                SmallGroups.guard(v.valueTenge(), v.customers()));
    }

    private static Payments payments(PaymentRow p) {
        return new Payments(p.mode(), SmallGroups.guard(p.payments(), p.customers()), SmallGroups.guard(p.amountTenge(), p.customers()),
                SmallGroups.guard(p.refundedTenge(), p.customers()));
    }

    @Transactional(readOnly = true)
    public SupplyDemand supplyDemand(OffsetDateTime from, OffsetDateTime to, String city) {
        ReportingWindow w = ReportingWindow.of(from, to);
        requireCity(city);
        List<CitySupplyDemand> cities = funnels.supplyDemand(w.from(), w.to(), city).stream().map(c -> {
            Long orders = SmallGroups.guard(c.orders(), c.customers());
            Long perSpecialist = orders == null || c.specialists() == 0 ? null : orders * 100 / c.specialists();
            return new CitySupplyDemand(c.city(), c.offers(), c.partners(), c.specialists(), orders,
                    SmallGroups.guard(c.completed(), c.customers()), SmallGroups.count(c.customers()), perSpecialist);
        }).toList();
        return new SupplyDemand(scope(w, city, Map.of(
                "supply", "Today's published offers, their companies, and the active unrestricted specialists of those companies",
                "demand", "Orders created in the period, by the city the order was placed in")), cities);
    }

    private static Scope scope(ReportingWindow w, String city, Map<String, String> definitions) {
        return new Scope(w.from().toString(), w.to().toString(), city, SmallGroups.MINIMUM, definitions);
    }

    private static void requireCity(String city) {
        if (city != null && !city.matches("[a-z][a-z-]{1,39}")) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_city", "Unknown city format");
        }
    }
}
