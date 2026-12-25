package com.zangar.homeservices.analytics.application;

import com.zangar.homeservices.analytics.application.ReportModels.Export;
import com.zangar.homeservices.analytics.application.ReportModels.Metric;
import com.zangar.homeservices.analytics.application.ReportModels.Preview;
import com.zangar.homeservices.analytics.domain.ReportFilter;
import com.zangar.homeservices.analytics.infrastructure.ReportRepository;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Report preview and CSV export (slot 096). Aggregates and per-order rows contain no customer identity, address, phone or
 * free text; the export is capped at {@link #MAX_EXPORT_ROWS} rows and says so when truncated. Finance reports cover the
 * payments of orders created in the period.
 */
@Service
public class ReportService {
    public static final int MAX_EXPORT_ROWS = 10_000;

    private final ReportRepository repository;

    ReportService(ReportRepository repository) {
        this.repository = repository;
    }

    @Transactional(readOnly = true)
    public Preview preview(ReportFilter f) {
        Map<String, Long> cur = totals(f);
        Map<String, Long> prev = totals(f.previous());
        List<Metric> metrics = new ArrayList<>();
        cur.forEach((k, v) -> metrics.add(new Metric(k, v, prev.getOrDefault(k, 0L))));
        return new Preview(f.type(), f.from().toString(), f.to().toString(), f.group(), metrics, repository.series(f),
                Map.of("revenueTenge", "Net paid amount (paid minus refunded) of the orders in scope",
                        "scope", "Orders created in the period that match the filters; finance covers their payments"));
    }

    private Map<String, Long> totals(ReportFilter f) {
        long[] v = repository.totals(f);
        return named(f.type(), v);
    }

    private static Map<String, Long> named(String type, long[] v) {
        Map<String, Long> m = new LinkedHashMap<>();
        switch (type) {
            case "finance" -> { m.put("payments", v[0]); m.put("succeededTenge", v[1]); m.put("commissionTenge", v[2]); m.put("refundedTenge", v[3]); m.put("failed", v[4]); }
            case "business" -> { m.put("activePartners", v[0]); m.put("orders", v[1]); m.put("completed", v[2]); m.put("revenueTenge", v[3]); }
            default -> {
                m.put("orders", v[0]); m.put("paidOrders", v[1]); m.put("revenueTenge", v[2]); m.put("cancelled", v[3]);
                m.put("avgCheckTenge", v[1] > 0 ? v[2] / v[1] : 0);
            }
        }
        return m;
    }

    /** One audited export: the rows and the audit event share one transaction. */
    @Transactional
    public Export export(Jwt actor, ReportFilter f) {
        String name = "zangar-" + f.type() + "-" + f.from().toLocalDate() + "_" + f.to().toLocalDate() + ".csv";
        ReportRepository.Table table = repository.export(f, MAX_EXPORT_ROWS);
        boolean truncated = table.rows().size() > MAX_EXPORT_ROWS;
        repository.audit(actor, f.type());
        return new Export(name, table.header(), truncated ? table.rows().subList(0, MAX_EXPORT_ROWS) : table.rows(), truncated);
    }
}
