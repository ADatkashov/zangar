package com.zangar.beauty.promo.infrastructure;

import com.zangar.beauty.shared.Shards;
import java.time.Instant;
import java.time.ZoneOffset;
import org.springframework.stereotype.Repository;

/** Refused codes per account. A global table (primary shard), so the limit holds across cities. */
@Repository
public class PromoAttemptRepository {
    private final Shards shards;

    PromoAttemptRepository(Shards shards) {
        this.shards = shards;
    }

    public long recent(String subject, Instant since) {
        return shards.global().sql("SELECT count(*) FROM beauty_promo_failure WHERE subject = :subject AND created_at > :since")
                .param("subject", subject).param("since", since.atOffset(ZoneOffset.UTC)).query(Long.class).single();
    }

    public void record(String subject, String reason, Instant now) {
        shards.global().sql("INSERT INTO beauty_promo_failure (subject, reason, created_at) VALUES (:subject, :reason, :now)")
                .param("subject", subject).param("reason", reason).param("now", now.atOffset(ZoneOffset.UTC)).update();
    }
}
