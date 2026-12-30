package com.zangar.platformcore.identity.application;

import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.hub.InboundHandler;
import com.zangar.platformcore.channel.domain.StreamDefinition;
import com.zangar.platformcore.identity.domain.Choice;
import com.zangar.platformcore.identity.domain.Fields;
import com.zangar.platformcore.identity.domain.RecordKind;
import com.zangar.platformcore.identity.infrastructure.ChoiceStore;
import com.zangar.platformcore.identity.infrastructure.ErasureStore;
import com.zangar.platformcore.identity.infrastructure.PublishedState;
import com.zangar.platformcore.identity.infrastructure.RecordStore;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.binder.MeterBinder;
import java.time.Duration;
import java.util.Arrays;
import java.util.List;
import java.util.Set;
import java.util.function.Consumer;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.SchedulingConfigurer;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * The identity module (ADR-025): users, operators, consents, devices, erasure and retention. Off unless switched on;
 * switched off it accepts no identity event and publishes no stream, and the senders' events wait in their outboxes.
 */
@Configuration
@ConditionalOnProperty(name = "zangar.core.identity.enabled", havingValue = "true")
@EnableScheduling
public class IdentityModule {
    private static final Set<String> DOMAINS = Set.of("home", "beauty");

    /** Gauges that show a deletion that is pending, refused or not yet confirmed. */
    @Bean
    MeterBinder identityErasureGauges(ErasureStore erasures,
            @Value("${zangar.core.identity.erasure-domains:home,beauty}") String domains) {
        Set<String> required = required(domains);
        return meters -> {
            Gauge.builder("zangar.identity.erasure.pending", erasures::pending).register(meters);
            Gauge.builder("zangar.identity.erasure.blocked", erasures::blocked).register(meters);
            Gauge.builder("zangar.identity.erasure.unacknowledged", () -> erasures.unacknowledged(required))
                    .register(meters);
            Gauge.builder("zangar.identity.erasure.residual", erasures::residual).register(meters);
        };
    }

    /** The domains that have to agree to a deletion and then confirm their purge. */
    private static Set<String> required(String domains) {
        Set<String> required = Arrays.stream(domains.split(",")).map(String::trim).collect(Collectors.toSet());
        if (required.isEmpty() || !DOMAINS.containsAll(required)) {
            throw new IllegalStateException("zangar.core.identity.erasure-domains must name home and/or beauty");
        }
        return required;
    }

    @Bean
    Projector identityProjector(RecordStore records, ChoiceStore choices, PublishedState published) {
        return new Projector(records, choices, published);
    }

    @Bean
    RecordChanges identityRecordChanges(RecordStore records, ErasureStore erasures, Projector projector,
            Erasure erasure) {
        return new RecordChanges(records, erasures, projector, erasure);
    }

    @Bean
    ChoiceChanges identityChoiceChanges(RecordStore records, ChoiceStore choices, ErasureStore erasures,
            Projector projector) {
        return new ChoiceChanges(records, choices, erasures, projector);
    }

    @Bean
    Erasure identityErasure(RecordStore records, ChoiceStore choices, ErasureStore erasures, Projector projector,
            List<SubjectHolder> holders, @Value("${zangar.core.identity.erasure-domains:home,beauty}") String domains) {
        return new Erasure(records, choices, erasures, projector, holders, required(domains));
    }

    @Bean
    Reconciliation identityReconciliation(RecordStore records, ChoiceStore choices, ErasureStore erasures) {
        return new Reconciliation(records, choices, erasures);
    }

    @Bean
    Retention identityRetention(RecordStore records, ChoiceStore choices, ErasureStore erasures,
            TransactionTemplate transaction, MeterRegistry meters,
            @Value("${zangar.core.identity.retention.removed-records:P30D}") Duration removed,
            @Value("${zangar.core.identity.retention.personal-copy:P30D}") Duration copy,
            @Value("${zangar.core.identity.retention.consent-evidence:}") String evidence) {
        return new Retention(new Retention.Periods(removed, copy,
                evidence.isBlank() ? null : Duration.parse(evidence)), records, choices, erasures, transaction,
                meters);
    }

    @Bean
    SchedulingConfigurer identityRetentionSchedule(Retention retention,
            @Value("${zangar.core.identity.retention.interval:PT1H}") Duration interval) {
        return registrar -> registrar.addFixedDelayTask(retention::enforce, interval);
    }

    /** A pending deletion is looked at again, for obstacles that go away without an identity event. */
    @Bean
    SchedulingConfigurer identityErasureSchedule(Erasure erasure, TransactionTemplate transaction,
            @Value("${zangar.core.identity.retention.interval:PT1H}") Duration interval) {
        return registrar -> registrar.addFixedDelayTask(
                () -> transaction.executeWithoutResult(t -> erasure.reconsiderAll()), interval);
    }

    /** One stream per domain, readable only by it. */
    @Bean
    StreamDefinition identityHomeStream() {
        return new StreamDefinition(PublishedState.stream("home"), Set.of("home"));
    }

    @Bean
    StreamDefinition identityBeautyStream() {
        return new StreamDefinition(PublishedState.stream("beauty"), Set.of("beauty"));
    }

    @Bean
    InboundHandler identityProfile(RecordChanges records) {
        return record(RecordKind.PROFILE, records);
    }

    @Bean
    InboundHandler identityAddress(RecordChanges records) {
        return record(RecordKind.ADDRESS, records);
    }

    @Bean
    InboundHandler identityOperator(RecordChanges records) {
        return record(RecordKind.OPERATOR, records);
    }

    @Bean
    InboundHandler identityDevice(RecordChanges records) {
        return record(RecordKind.DEVICE, records);
    }

    @Bean
    InboundHandler identityDeliveryPref(RecordChanges records) {
        return record(RecordKind.DELIVERY_PREF, records);
    }

    @Bean
    InboundHandler identityConsent(ChoiceChanges choices) {
        return fact(Choice.Kind.CONSENT.eventType(), event -> choices.apply(Choice.Kind.CONSENT, event));
    }

    @Bean
    InboundHandler identityPreference(ChoiceChanges choices) {
        return fact(Choice.Kind.NOTIFICATION.eventType(), event -> choices.apply(Choice.Kind.NOTIFICATION, event));
    }

    @Bean
    InboundHandler identityAccountErased(Erasure erasure) {
        return fact("identity.account.erased", erasure::erase);
    }

    @Bean
    InboundHandler identityErasureAcknowledged(Erasure erasure) {
        return fact("identity.erasure.acknowledged", erasure::acknowledge);
    }

    @Bean
    InboundHandler identityErasureCleared(Erasure erasure) {
        return fact("identity.erasure.cleared", event -> erasure.answer(event, false));
    }

    @Bean
    InboundHandler identityErasureBlocked(Erasure erasure) {
        return fact("identity.erasure.blocked", event -> erasure.answer(event, true));
    }

    private static InboundHandler record(RecordKind kind, RecordChanges records) {
        return handler(kind.eventType(), InboundHandler.Ordering.STATE, event -> records.apply(kind, event));
    }

    private static InboundHandler fact(String type, Consumer<Envelope> action) {
        return handler(type, InboundHandler.Ordering.FACT, action);
    }

    private static InboundHandler handler(String type, InboundHandler.Ordering ordering, Consumer<Envelope> action) {
        return new InboundHandler() {
            @Override
            public String type() {
                return type;
            }

            @Override
            public Ordering ordering() {
                return ordering;
            }

            @Override
            public Set<String> sources() {
                return DOMAINS;
            }

            @Override
            public void handle(Envelope event) {
                try {
                    action.accept(event);
                } catch (Fields.Invalid e) {
                    throw new Rejected("invalid_payload", false);
                } catch (Erasure.UnknownErasure e) {
                    throw new Rejected("unknown_erasure", true);
                }
            }
        };
    }
}
