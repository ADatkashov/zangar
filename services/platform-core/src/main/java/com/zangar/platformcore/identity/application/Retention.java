package com.zangar.platformcore.identity.application;

import com.zangar.platformcore.identity.infrastructure.ChoiceStore;
import com.zangar.platformcore.identity.infrastructure.ErasureStore;
import com.zangar.platformcore.identity.infrastructure.RecordStore;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.transaction.support.TransactionOperations;

/**
 * Enforces the configured retention. The legal periods are not decided, so: what can be rebuilt from a domain (removal
 * markers, the staging copy) expires, and what cannot (consent evidence, erasure markers) is kept until a period is
 * configured. Erasure markers never expire: they stop an erased person from coming back.
 */
public class Retention {
    /** A null consent evidence period means: keep. */
    public record Periods(Duration removedRecords, Duration personalCopy, Duration consentEvidence) {
        public Periods {
            require(removedRecords, Duration.ofDays(1), "removed-records");
            require(personalCopy, Duration.ofDays(1), "personal-copy");
            if (consentEvidence != null) {
                require(consentEvidence, Duration.ofDays(1), "consent-evidence");
            }
        }

        private static void require(Duration value, Duration min, String name) {
            if (value == null || value.compareTo(min) < 0) {
                throw new IllegalStateException("zangar.core.identity.retention." + name + " must be at least " + min);
            }
        }
    }

    public record Report(int removedRecords, int copyOfErased, int copyExpired, int consentEvidence) { }

    private static final Logger log = LoggerFactory.getLogger(Retention.class);
    private final Periods periods;
    private final RecordStore records;
    private final ChoiceStore choices;
    private final ErasureStore erasures;
    private final TransactionOperations transaction;
    private final MeterRegistry meters;

    public Retention(Periods periods, RecordStore records, ChoiceStore choices, ErasureStore erasures,
            TransactionOperations transaction, MeterRegistry meters) {
        this.periods = periods;
        this.records = records;
        this.choices = choices;
        this.erasures = erasures;
        this.transaction = transaction;
        this.meters = meters;
    }

    public Report enforce() {
        Report report = transaction.execute(tx -> {
            records.lock();
            return new Report(records.purgeRemoved(periods.removedRecords().toSeconds()), erasures.eraseCopy(),
                    erasures.expireCopy(periods.personalCopy().toSeconds()), periods.consentEvidence() == null ? 0
                            : choices.purgeEvidence(periods.consentEvidence().toSeconds()));
        });
        count("removed_records", report.removedRecords());
        count("copy_erased", report.copyOfErased());
        count("copy_expired", report.copyExpired());
        count("consent_evidence", report.consentEvidence());
        if (report.removedRecords() + report.copyOfErased() + report.copyExpired() + report.consentEvidence() > 0) {
            log.info("identity retention {}", report);
        }
        return report;
    }

    private void count(String what, int rows) {
        meters.counter("zangar.identity.retention.removed", "what", what).increment(rows);
    }
}
