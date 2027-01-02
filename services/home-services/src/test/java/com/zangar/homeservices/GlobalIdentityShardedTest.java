package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;

import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.globalsync.application.Backfill;
import com.zangar.homeservices.globalsync.application.ErasureWorker;
import com.zangar.homeservices.globalsync.application.StreamPulls;
import com.zangar.homeservices.shared.Shards;
import com.zangar.homeservices.trust.infrastructure.CentralAuditRelay;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

/** The identity channel with two home shards, as the runtime role. */
@SpringBootTest
@DirtiesContext
class GlobalIdentityShardedTest {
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
        PLATFORM.identity(r);
    }

    @Autowired StreamPulls streams;
    @Autowired ErasureWorker erasures;
    @Autowired Backfill backfill;
    @Autowired CentralAuditRelay relay;
    @Autowired Shards shards;
    @Autowired MeterRegistry meters;
    @MockitoBean IdentityAdminClient identities;

    @Test
    void restrictionsReachEveryShardAndAnErasureClearsBoth() {
        String subject = "sharded-" + BookingApiTest.uid();
        var first = CLUSTER.sql;
        var second = new JdbcTemplate(SECOND.owner());
        first.update("INSERT INTO user_profile(subject, display_name) VALUES (?, 'A')", subject);
        backfill.run();
        send();
        PLATFORM.publish("identity-home", "account", subject,
                "{\"notifications\":{\"client\":{\"push\":false}}}");
        streams.pull();
        for (var database : List.of(first, second)) {
            assertThat(count(database, "global_restriction", subject)).isOne();
        }

        PLATFORM.publish("identity-home", "account", subject, null);
        streams.pull();
        // Only the primary acts on a deletion.
        assertThat(count(first, "global_erasure", subject)).isOne();
        assertThat(count(second, "global_erasure", subject)).isZero();
        erasures.run();
        send();
        for (var database : List.of(first, second)) {
            assertThat(count(database, "global_restriction", subject)).isZero();
            assertThat(count(database, "user_profile", subject)).isZero();
        }
        Mockito.verify(identities).disableUser(subject);
        assertThat(PLATFORM.allOfType("identity.erasure.acknowledged")).hasSize(1);
        assertThat(PLATFORM.allOfType("identity.profile.state")).hasSize(1);
    }

    @Test
    void quietHoursReachEveryShardAndEachShardReportsItsOwnLag() {
        String subject = "quiet-" + BookingApiTest.uid();
        PLATFORM.publish("identity-home", "account", subject, "{\"marketing\":{\"CLIENT\":{\"delivery\":"
                + "{\"quietStartMinute\":1320,\"quietEndMinute\":420,\"maxPerWeek\":7}}}}");
        streams.pull();

        for (var database : List.of(CLUSTER.sql, new JdbcTemplate(SECOND.owner()))) {
            assertThat(database.queryForList("SELECT value FROM global_restriction WHERE subject = ? "
                    + "AND kind = 'quiet' ORDER BY name", Integer.class, subject)).containsExactly(420, 1320);
        }
        assertThat(meters.get("zangar.global.projection.lag").tag("stream", "identity-home").gauges())
                .extracting(g -> g.getId().getTag("shard")).containsExactlyInAnyOrder("home-1", "home-2");
    }

    private void send() {
        while (relay.send() > 0) {
            // one batch at a time
        }
    }

    private static long count(JdbcTemplate database, String table, String subject) {
        return database.queryForObject("SELECT count(*) FROM " + table + " WHERE subject = ?", Long.class, subject);
    }
}
