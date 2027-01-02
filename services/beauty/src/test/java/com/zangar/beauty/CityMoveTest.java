package com.zangar.beauty;

import static com.zangar.beauty.BookingTestBase.BARBER;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.admin.ShardConnector;
import com.zangar.dbrouting.rebalance.CityMigrator;
import com.zangar.dbrouting.rebalance.TablePlan;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.dbrouting.routing.RoutedExecutor;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Consumer;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** Stage 7 on the real beauty schema: a city moves, double-booking protection holds on both shards, and it returns. */
@SpringBootTest(properties = "zangar.control.bootstrap-super-admins=ctl-1")
@AutoConfigureMockMvc
@DirtiesContext
@Import(TestFeatureFlags.class)
class CityMoveTest {
    static final RoutedCluster CLUSTER = new RoutedCluster("almaty", "astana");
    static final RoutedCluster.SecondShard SECOND = CLUSTER.addSecondShard();
    private static final ObjectMapper JSON = new ObjectMapper();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        r.add("DB_URL", () -> "jdbc:postgresql://127.0.0.1:1/unused");
        r.add("DB_USER", () -> "unused");
        r.add("DB_PASSWORD", () -> "unused");
        r.add("zangar.routing.enabled", () -> "true");
        r.add("zangar.routing.shard", () -> "beauty-1");
        r.add("zangar.routing.snapshot-file", () -> CLUSTER.snapshot.toString());
        r.add("zangar.routing.signing-key", () -> RoutedCluster.SIGNING_KEY);
        r.add("zangar.routing.refresh", () -> "PT0.2S");
        r.add("TEST_SHARD_USER", () -> RoutedCluster.RUNTIME_USER);
        r.add("TEST_SHARD_PASSWORD", () -> RoutedCluster.RUNTIME_PASSWORD);
        r.add("spring.flyway.enabled", () -> "false");
        r.add("OIDC_ISSUER", () -> "https://issuer.test");
        r.add("OIDC_AUDIENCE", () -> "zangar-api");
        r.add("OIDC_JWK_SET_URI", () -> "http://localhost:9/jwks");
    }

    @Autowired MockMvc mvc;

    private final JdbcTemplate first = CLUSTER.sql;
    private final JdbcTemplate second = new JdbcTemplate(SECOND.owner());
    private final UUID almaty = CityIds.of("almaty");
    private final ShardConnector connector =
            shard -> shard.code().equals("beauty-2") ? SECOND.owner() : CLUSTER.owner;

    private record Offer(String service, String consumer) { }

    private CityMigrator migrator(Consumer<CityMigrator.Step> listener) {
        return new CityMigrator(CLUSTER.platform, connector, listener);
    }

    @Test
    void aCityMovesWithItsDoubleBookingProtectionAndComesBack() throws Exception {
        Offer moving = offer("almaty");
        Offer staying = offer("astana");
        book(moving, "10:00").andExpect(status().isCreated());
        book(staying, "14:00").andExpect(status().isCreated());
        UUID appointment = first.queryForObject("SELECT id FROM appointment_request WHERE city_id = ?", UUID.class,
                almaty);
        assertThat(first.update("UPDATE appointment_request a SET specialist_id = (SELECT s.id FROM specialist s "
                + "WHERE s.partner_id = a.partner_id LIMIT 1) WHERE a.id = ?", appointment)).isOne();
        applyPromo(moving, appointment);
        TablePlan plan = TablePlan.load(CLUSTER.owner, "beauty");

        // A writer that never asks a router: it commits against the old shard until the database itself refuses.
        int version = version(first, appointment);
        AtomicInteger acknowledged = new AtomicInteger();
        CompletableFuture<Throwable> writer = CompletableFuture.supplyAsync(() -> {
            try {
                while (true) {
                    first.update("UPDATE appointment_request SET version = version + 1 WHERE id = ?", appointment);
                    acknowledged.incrementAndGet();
                }
            } catch (RuntimeException refused) {
                return refused;
            }
        });

        CityMigrator.Result moved = migrator(step -> {
            if (step == CityMigrator.Step.INITIAL_COPY) {
                perform(() -> book(moving, "11:00").andExpect(status().isCreated()));
            }
            if (step == CityMigrator.Step.FENCED) {
                perform(() -> book(moving, "12:00").andExpect(status().isServiceUnavailable()));
                perform(() -> book(staying, "15:00").andExpect(status().isCreated()));
            }
        }).migrate(new CityMigrator.Request(plan, almaty, SECOND.logicalShard(), false, false));
        assertThat(moved.reached()).isEqualTo(CityMigrator.Step.SWITCHED);
        assertThat(RoutedExecutor.fenceRejected((RuntimeException) writer.get(30, TimeUnit.SECONDS))).isTrue();
        assertThat(acknowledged.get()).isPositive();
        assertThat(version(second, appointment)).as("every acknowledged write arrived")
                .isEqualTo(version + acknowledged.get());
        assertThat(appointments(second)).isEqualTo(appointments(first)).hasSize(2);
        assertThat(second.queryForObject("SELECT count(*) FROM appointment_request WHERE city_id <> ?",
                Integer.class, almaty)).isZero();
        assertThat(second.queryForObject("SELECT count(*) FROM appointment_item", Integer.class)).isEqualTo(2);
        assertThat(second.queryForObject("SELECT count(*) FROM beauty_promo_ledger l JOIN beauty_promo_redemption r "
                + "ON r.id = l.redemption_id JOIN beauty_promo_code p ON p.id = r.promo_id WHERE l.city_id = ?",
                Integer.class, almaty)).isOne();

        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        Thread.sleep(400);
        book(moving, "12:00").andExpect(status().isServiceUnavailable());
        book(staying, "16:00").andExpect(status().isCreated());
        assertThatThrownBy(() -> first.update("UPDATE appointment_request SET version = version + 1 WHERE id = ?",
                appointment)).satisfies(e -> assertThat(RoutedExecutor.fenceRejected((RuntimeException) e)).isTrue());

        // The same specialist and time on the new shard is refused by the moved constraint.
        assertThatThrownBy(() -> copy(appointment, moving.consumer() + "-2", Duration.ZERO))
                .hasMessageContaining("ex_specialist_live_interval");
        // A free time is accepted. It overlaps what that client holds in the other city, on the other shard.
        copy(appointment, staying.consumer(), Duration.ofHours(4));

        assertThatThrownBy(() -> migrator(s -> { }).reverse(moved.migrationId(), plan))
                .isInstanceOf(RoutingException.class).hasMessageContaining("ex_consumer_live_interval")
                .hasMessageNotContaining(staying.consumer());
        assertThat(new JdbcTemplate(CLUSTER.platform).queryForObject("SELECT string_agg(detail, ' ') FROM "
                + "shard_migration_event", String.class)).doesNotContain(staying.consumer());
        second.update("UPDATE appointment_request SET version = version + 1 WHERE id = ?", appointment);

        second.update("UPDATE appointment_request SET consumer_subject = 'someone-else' WHERE consumer_subject = ?",
                staying.consumer());
        assertThat(migrator(s -> { }).reverse(moved.migrationId(), plan).reached())
                .isEqualTo(CityMigrator.Step.SWITCHED);
        assertThat(appointments(first)).isEqualTo(appointments(second)).hasSize(3);
        assertThatThrownBy(() -> copy(first, appointment, "third", Duration.ZERO))
                .hasMessageContaining("ex_specialist_live_interval");
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        Thread.sleep(400);
        book(moving, "17:00").andExpect(status().isCreated());
    }

    /** A salon code on the visit, so that the move has to carry the promo tables with their parents. */
    private void applyPromo(Offer offer, UUID appointment) throws Exception {
        String biz = first.queryForObject("SELECT m.subject FROM partner_member m JOIN appointment_request a "
                + "ON a.partner_id = m.partner_id WHERE a.id = ?", String.class, appointment);
        ok(post("/api/v1/partner/promo-codes").with(as(biz, "business")),
                "{\"code\":\"MOVE\",\"kind\":\"fixed\",\"value\":100,\"startsAt\":\"" + Instant.now().minusSeconds(60)
                        + "\",\"endsAt\":\"" + Instant.now().plusSeconds(86400) + "\"}");
        mvc.perform(put("/api/v1/consumer/appointments/" + appointment + "/promo").with(as(offer.consumer(), "consumer"))
                .contentType("application/json").content("{\"code\":\"MOVE\"}")).andExpect(status().isOk());
    }

    private static int version(JdbcTemplate db, UUID appointment) {
        return db.queryForObject("SELECT version FROM appointment_request WHERE id = ?", Integer.class, appointment);
    }

    private void copy(UUID appointment, String consumer, Duration later) {
        copy(second, appointment, consumer, later);
    }

    /** Another appointment like the given one, the way a writer on that shard would add it. */
    private static void copy(JdbcTemplate db, UUID appointment, String consumer, Duration later) {
        UUID id = UUID.randomUUID();
        db.update("INSERT INTO appointment_request SELECT (jsonb_populate_record(a, jsonb_build_object("
                + "'id', ?::uuid, 'consumer_subject', ?::text, 'idempotency_key', ?::text, "
                + "'appointment_number', nextval('appointment_number_seq'), "
                + "'slot_start', a.slot_start + make_interval(secs => ?), "
                + "'slot_end', a.slot_end + make_interval(secs => ?)))).* "
                + "FROM appointment_request a WHERE a.id = ?",
                id.toString(), consumer, id.toString(), later.toSeconds(), later.toSeconds(), appointment);
    }

    private List<String> appointments(JdbcTemplate db) {
        return db.queryForList("SELECT concat_ws('|', id, city_id, appointment_number, status, version, "
                + "extract(epoch FROM slot_start)) FROM appointment_request WHERE city_id = ? ORDER BY id",
                String.class, almaty);
    }

    private interface Request {
        void run() throws Exception;
    }

    private static void perform(Request request) {
        try {
            request.run();
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private Offer offer(String city) throws Exception {
        String biz = "biz-" + UUID.randomUUID();
        ok(post("/api/v1/control/partners").with(jwt().jwt(j -> j.subject("ctl-1")
                        .audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"))),
                "{\"name\":\"S " + city + "\",\"city\":\"" + city + "\",\"addressText\":\"Abay 1\",\"memberSubject\":\""
                        + biz + "\"}");
        StringBuilder days = new StringBuilder();
        for (int weekday = 1; weekday <= 7; weekday++) {
            days.append(weekday > 1 ? "," : "")
                    .append("{\"weekday\":" + weekday + ",\"startTime\":\"09:00:00\",\"endTime\":\"20:00:00\"}");
        }
        mvc.perform(put("/api/v1/partner/schedule").with(as(biz, "business")).contentType("application/json")
                .content("{\"days\":[" + days + "]}")).andExpect(status().isNoContent());
        ok(post("/api/v1/partner/specialists").with(as(biz, "business")), "{\"name\":\"Master\"}");
        String service = ok(post("/api/v1/partner/services").with(as(biz, "business")), "{\"categoryId\":\"" + BARBER
                + "\",\"titleRu\":\"Cut\",\"priceType\":\"fixed\",\"priceFromTenge\":5000,\"durationMinutes\":30,"
                + "\"bufferMinutes\":0,\"active\":true}").get("id").asString();
        return new Offer(service, "c-" + UUID.randomUUID());
    }

    private ResultActions book(Offer offer, String time) throws Exception {
        ZoneId zone = ZoneId.of("Asia/Almaty");
        String slot = ZonedDateTime.of(LocalDate.now(zone).plusDays(2), LocalTime.parse(time), zone)
                .toOffsetDateTime().toString();
        return mvc.perform(post("/api/v1/consumer/appointments").with(as(offer.consumer(), "consumer"))
                .header("Idempotency-Key", "key-" + UUID.randomUUID()).contentType("application/json")
                .content("{\"serviceId\":\"" + offer.service() + "\",\"slotStart\":\"" + slot + "\"}"));
    }

    private JsonNode ok(MockHttpServletRequestBuilder request, String content) throws Exception {
        return JSON.readTree(mvc.perform(request.contentType("application/json").content(content))
                .andExpect(status().is2xxSuccessful()).andReturn().getResponse().getContentAsString());
    }

    private static JwtRequestPostProcessor as(String subject, String role) {
        return jwt().jwt(j -> j.subject(subject)).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }
}
