package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.marketing.application.PartnerLeadModels.Breakdown;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.FunnelReport;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.FunnelRow;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.StageStat;
import com.zangar.homeservices.marketing.domain.PartnerFunnel.Stage;
import com.zangar.homeservices.marketing.infrastructure.PartnerLeadRepository;
import com.zangar.homeservices.web.ControlQuery;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.function.Function;
import org.springframework.stereotype.Service;

/** Counts of the partner funnel; contains no lead and no contact. */
@Service
public class PartnerFunnelService {
    private static final List<Stage> FUNNEL = List.of(Stage.NEW_LEAD, Stage.CONTACTED, Stage.INTERESTED, Stage.REGISTERED,
            Stage.ONBOARDING, Stage.ACTIVE, Stage.RETAINED);

    private final PartnerLeadRepository leads;

    PartnerFunnelService(PartnerLeadRepository leads) {
        this.leads = leads;
    }

    /** from/to select leads by the time they were entered (from inclusive, to exclusive). */
    public FunnelReport report(String direction, String city, String source, OffsetDateTime from, OffsetDateTime to) {
        if (from != null && to != null && !from.isBefore(to)) throw ControlQuery.invalid("from must be before to");
        List<FunnelRow> rows = leads.funnel(direction, city, source, from, to);
        Breakdown all = breakdown("all", rows);
        List<StageStat> stages = new ArrayList<>();
        Long previous = null;
        for (Stage stage : FUNNEL) {
            long reached = all.reached().get(stage);
            Double conversion = previous == null || previous == 0 ? null : (double) reached / previous;
            long current = rows.stream().filter(r -> r.stage() == stage).mapToLong(FunnelRow::count).sum();
            stages.add(new StageStat(stage, current, reached, conversion));
            previous = reached;
        }
        Map<String, Long> reasons = new LinkedHashMap<>();
        rows.stream().filter(r -> r.lostReason() != null).forEach(r -> reasons.merge(r.lostReason(), r.count(), Long::sum));
        return new FunnelReport(all.total(), stages, all.lost(), reasons, group(rows, FunnelRow::source), group(rows, FunnelRow::city));
    }

    private static List<Breakdown> group(List<FunnelRow> rows, Function<FunnelRow, String> key) {
        Map<String, List<FunnelRow>> groups = new TreeMap<>();
        rows.forEach(r -> groups.computeIfAbsent(key.apply(r), k -> new ArrayList<>()).add(r));
        return groups.entrySet().stream().map(e -> breakdown(e.getKey(), e.getValue())).toList();
    }

    private static Breakdown breakdown(String key, List<FunnelRow> rows) {
        Map<Stage, Long> reached = new EnumMap<>(Stage.class);
        FUNNEL.forEach(s -> reached.put(s, 0L));
        long total = 0;
        long lost = 0;
        for (FunnelRow r : rows) {
            total += r.count();
            if (r.stage() == Stage.LOST) lost += r.count();
            Stage furthest = r.stage() == Stage.LOST ? r.lostFromStage() : r.stage();
            FUNNEL.stream().filter(s -> s.ordinal() <= furthest.ordinal()).forEach(s -> reached.merge(s, r.count(), Long::sum));
        }
        return new Breakdown(key, total, lost, reached);
    }
}
