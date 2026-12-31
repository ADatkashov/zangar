package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;

import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.shared.Shards;
import com.zangar.homeservices.trust.infrastructure.CentralAuditRelay;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

/** Two home shards: each queues its own events, as the runtime role, and the sender says which shard they are from. */
@SpringBootTest
@DirtiesContext
class CentralAuditShardedTest {
    private static final CentralAuditStub PLATFORM = new CentralAuditStub();
    static final RoutedCluster CLUSTER = new RoutedCluster("almaty", "astana");
    static final RoutedCluster.SecondShard SECOND = CLUSTER.addSecondShard();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        List.of(new String[] {"DB_URL", "jdbc:postgresql://127.0.0.1:1/unused"}, new String[] {"DB_USER", "unused"},
                        new String[] {"DB_PASSWORD", "unused"}, new String[] {"zangar.routing.enabled", "true"},
                        new String[] {"zangar.routing.primary-shard", "home-1"},
                        new String[] {"zangar.routing.snapshot-file", CLUSTER.snapshot.toString()},
                        new String[] {"zangar.routing.signing-key", RoutedCluster.SIGNING_KEY},
                        new String[] {"TEST_SHARD_USER", RoutedCluster.RUNTIME_USER},
                        new String[] {"TEST_SHARD_PASSWORD", RoutedCluster.RUNTIME_PASSWORD},
                        new String[] {"spring.flyway.enabled", "false"},
                        new String[] {"OIDC_ISSUER", "https://issuer.test"}, new String[] {"OIDC_AUDIENCE", "zangar-api"},
                        new String[] {"OIDC_JWK_SET_URI", "http://localhost:9/jwks"})
                .forEach(pair -> r.add(pair[0], () -> pair[1]));
        PLATFORM.configure(r);
    }

    @Autowired SecurityEvents events;
    @Autowired CentralAuditRelay relay;
    @Autowired Shards shards;

    @Test
    void everyShardQueuesAndSendsItsOwnEvents() {
        for (String shard : List.of("home-1", "home-2")) {
            shards.on(shard, () -> {
                events.record(new SecurityEvents.Event(SecurityEvents.Type.SESSION_REVOKED, "actor-" + shard,
                        "account.session_revoke", "account", "actor-" + shard, null, null));
                return null;
            });
        }
        var first = CLUSTER.sql;
        var second = new JdbcTemplate(SECOND.owner());
        for (var database : List.of(first, second)) {
            assertThat(database.queryForObject("SELECT count(*) FROM global_outbox", Long.class)).isOne();
        }
        assertThat(relay.send()).isEqualTo(2);
        assertThat(PLATFORM.received).extracting(e -> e.get("payload").get("shard").asString() + " "
                + e.get("payload").get("actor").asString())
                .containsExactlyInAnyOrder("home-1 actor-home-1", "home-2 actor-home-2");
    }
}
