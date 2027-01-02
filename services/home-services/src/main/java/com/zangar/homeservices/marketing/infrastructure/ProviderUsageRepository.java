package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.domain.providers.SpendLedger;
import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneOffset;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Monthly (UTC) totals of paid provider usage in {@code mkt_provider_usage}; committed independently of the caller. */
@Repository
public class ProviderUsageRepository implements SpendLedger {
    private final JdbcClient jdbc;
    private final Clock clock;

    ProviderUsageRepository(JdbcClient jdbc, Clock clock) {
        this.jdbc = jdbc;
        this.clock = clock;
    }

    @Override
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public boolean reserve(String bucket, long units, long monthlyLimit) {
        jdbc.sql("INSERT INTO mkt_provider_usage (bucket, month) VALUES (:b, :m) ON CONFLICT (bucket, month) DO NOTHING")
                .param("b", bucket).param("m", month()).update();
        return jdbc.sql("UPDATE mkt_provider_usage SET used_units = used_units + :u, operations = operations + 1 "
                        + "WHERE bucket = :b AND month = :m AND used_units + :u <= :limit")
                .param("u", units).param("b", bucket).param("m", month()).param("limit", monthlyLimit).update() == 1;
    }

    @Override
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void adjust(String bucket, long delta) {
        jdbc.sql("UPDATE mkt_provider_usage SET used_units = greatest(0, used_units + :d) WHERE bucket = :b AND month = :m")
                .param("d", delta).param("b", bucket).param("m", month()).update();
    }

    private LocalDate month() {
        return LocalDate.now(clock.withZone(ZoneOffset.UTC)).withDayOfMonth(1);
    }
}
