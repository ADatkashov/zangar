package com.zangar.homeservices.marketing.application.business;

import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Membership;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.PromoCodeService;
import com.zangar.homeservices.marketing.application.PromoModels.PromoInput;
import com.zangar.homeservices.marketing.application.PromoModels.PromoView;
import com.zangar.homeservices.marketing.application.PromoModels.RedemptionView;
import com.zangar.homeservices.marketing.application.ReportingWindow;
import com.zangar.homeservices.marketing.application.business.PartnerMarketingModels.Acquisition;
import com.zangar.homeservices.marketing.application.business.PartnerMarketingModels.Money;
import com.zangar.homeservices.marketing.application.business.PartnerMarketingModels.OrderStats;
import com.zangar.homeservices.marketing.application.business.PartnerMarketingModels.PartnerPromoInput;
import com.zangar.homeservices.marketing.application.business.PartnerMarketingModels.PartnerStats;
import com.zangar.homeservices.marketing.domain.SmallGroups;
import com.zangar.homeservices.marketing.infrastructure.MoneyAnalyticsRepository;
import com.zangar.homeservices.marketing.infrastructure.PartnerMarketingRepository;

/**
 * A company's marketing: its own figures and its own partner-funded promo codes. The company always comes from the token
 * (ADR 015); a code of another company, or one funded by the platform, does not exist for the caller.
 */
@Service
public class PartnerMarketingService {
    private static final String FLAG = "marketing.promo_codes";

    private final PartnerAccess access;
    private final PartnerMarketingRepository repository;
    private final MoneyAnalyticsRepository money;
    private final PromoCodeService promos;
    private final MarketingFlags flags;

    PartnerMarketingService(PartnerAccess access, PartnerMarketingRepository repository, MoneyAnalyticsRepository money,
                            PromoCodeService promos, MarketingFlags flags) {
        this.access = access;
        this.repository = repository;
        this.money = money;
        this.promos = promos;
        this.flags = flags;
    }

    @Transactional(readOnly = true)
    public PartnerStats stats(String subject, OffsetDateTime from, OffsetDateTime to) {
        Membership m = access.permitted(subject, Permission.BOOKINGS_READ_ALL);
        ReportingWindow w = ReportingWindow.of(from, to);
        var o = repository.orders(m.partnerId(), w.from(), w.to());
        Acquisition acquisition = new Acquisition(SmallGroups.count(o.customers()), SmallGroups.part(o.newCustomers(), o.customers()),
                SmallGroups.part(o.customers() - o.newCustomers(), o.customers()), SmallGroups.part(o.repeatCustomers(), o.customers()),
                SmallGroups.shareBps(o.repeatCustomers(), o.customers()));
        return new PartnerStats(w.from().toString(), w.to().toString(),
                new OrderStats(o.created(), o.completed(), o.cancelled(), o.withPromo()), acquisition,
                PartnerAccess.allows(m.role(), Permission.FINANCE_READ) ? money(m.partnerId(), w) : null, SmallGroups.MINIMUM,
                Map.of("newCustomers", "First order with your company falls in the period; cancelled and declined orders do not count",
                        "repeatCustomers", "Two or more orders with your company up to the end of the period",
                        "statedServiceValue", "Agreed value of orders, not money received",
                        "confirmedPayments", "Payments recorded as successful in the period"));
    }

    private Money money(UUID partnerId, ReportingWindow w) {
        var stated = money.serviceValue(w.from(), w.to(), null, partnerId, false);
        var completed = money.serviceValue(w.from(), w.to(), null, partnerId, true);
        var paid = money.payments(w.from(), w.to(), null, partnerId).stream().filter(p -> "all".equals(p.mode())).findFirst();
        return new Money(stated.valueTenge(), stated.orders() - stated.priced(), completed.valueTenge(),
                paid.map(MoneyAnalyticsRepository.PaymentRow::payments).orElse(0L),
                paid.map(MoneyAnalyticsRepository.PaymentRow::amountTenge).orElse(0L),
                paid.map(MoneyAnalyticsRepository.PaymentRow::refundedTenge).orElse(0L));
    }

    @Transactional(readOnly = true)
    public List<PromoView> promos(String subject) {
        UUID partner = access.require(subject, Permission.FINANCE_READ);
        flags.require(FLAG);
        return promos.list(partner).stream().filter(p -> "partner".equals(p.funding())).toList();
    }

    /** The discount is funded by this company only and valid only for its own services. */
    @Transactional
    public PromoView create(String subject, PartnerPromoInput in) {
        UUID partner = access.require(subject, Permission.OFFERS_WRITE);
        flags.require(FLAG);
        if (in.endsAt() != null && !in.endsAt().isAfter(OffsetDateTime.now())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The promo period has already ended");
        }
        return promos.create(subject, new PromoInput(in.code(), in.kind(), in.value(), in.audienceRule(), null, partner, null,
                in.minOrderTenge(), in.maxDiscountTenge(), in.startsAt(), in.endsAt(), in.totalLimit(), in.perUserLimit(),
                in.budgetTenge(), "partner", null, false, null));
    }

    @Transactional
    public PromoView deactivate(String subject, UUID id) {
        UUID partner = access.require(subject, Permission.OFFERS_WRITE);
        flags.require(FLAG);
        own(partner, id);
        return promos.deactivate(id, partner);
    }

    /** Amounts and statuses only: the customer is never part of a redemption view. */
    @Transactional(readOnly = true)
    public List<RedemptionView> redemptions(String subject, UUID id) {
        UUID partner = access.require(subject, Permission.FINANCE_READ);
        flags.require(FLAG);
        own(partner, id);
        return promos.redemptions(id, partner);
    }

    private void own(UUID partner, UUID id) {
        PromoView p = promos.view(id);
        if (!partner.equals(p.partnerId()) || !"partner".equals(p.funding())) {
            throw new ApiException(HttpStatus.NOT_FOUND, "promo_not_found", "Promo code not found");
        }
    }
}
