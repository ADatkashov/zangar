package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

import com.zangar.dbrouting.admin.ShardConnector;
import com.zangar.dbrouting.rebalance.CityMigrator;
import com.zangar.dbrouting.rebalance.TablePlan;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.notifications.domain.PushProvider;
import com.zangar.homeservices.partitions.infrastructure.PartitionMaintenance;
import com.zangar.homeservices.shared.ReadCopySync;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.ApplicationContext;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;

/**
 * The specialist's app, payment callbacks, photos uploaded before their order, the push worker, the scheduled jobs and
 * health, in one instance over two home shards, for a company whose city moved to the second.
 */
@SpringBootTest(properties = {"zangar.control.bootstrap-super-admins=ctl", "zangar.routing.replication=PT1H",
        "zangar.payments.mode=online", "zangar.payments.provider=mock",
        "zangar.payments.webhook-secret=test-webhook-secret", "zangar.photos.provider=fake",
        "notifications.push.enabled=true"})
@AutoConfigureMockMvc
@DirtiesContext
class ShardedJobsTest {
    static final RoutedCluster CLUSTER = new RoutedCluster("almaty", "astana");
    static final RoutedCluster.SecondShard SECOND = CLUSTER.addSecondShard();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        List.of(new String[] {"DB_URL", "jdbc:postgresql://127.0.0.1:1/unused"}, new String[] {"DB_USER", "unused"},
                        new String[] {"DB_PASSWORD", "unused"}, new String[] {"zangar.routing.enabled", "true"},
                        new String[] {"zangar.routing.primary-shard", "home-1"},
                        new String[] {"zangar.routing.snapshot-file", CLUSTER.snapshot.toString()},
                        new String[] {"zangar.routing.signing-key", RoutedCluster.SIGNING_KEY},
                        new String[] {"zangar.routing.refresh", "PT0.2S"},
                        new String[] {"TEST_SHARD_USER", RoutedCluster.RUNTIME_USER},
                        new String[] {"TEST_SHARD_PASSWORD", RoutedCluster.RUNTIME_PASSWORD},
                        new String[] {"spring.flyway.enabled", "false"},
                        new String[] {"OIDC_ISSUER", "https://issuer.test"}, new String[] {"OIDC_AUDIENCE", "zangar-api"},
                        new String[] {"OIDC_JWK_SET_URI", "http://localhost:9/jwks"})
                .forEach(pair -> r.add(pair[0], () -> pair[1]));
    }

    @Autowired MockMvc mvc;
    @Autowired ReadCopySync sync;
    @Autowired ApplicationContext context;
    @Autowired PartitionMaintenance partitions;
    @MockitoBean PhotoStorage storage;
    @MockitoBean PushProvider push;

    private final JdbcTemplate first = CLUSTER.sql;
    private final JdbcTemplate second = new JdbcTemplate(SECOND.owner());
    private final ShardConnector connector =
            shard -> shard.code().equals("home-2") ? SECOND.owner() : CLUSTER.owner;

    private record Company(String business, String pro, String specialist, String service) { }

    @BeforeEach
    void fakes() {
        Mockito.when(storage.prepareUpload(any(), any(), Mockito.anyLong())).thenReturn(
                new PhotoStorage.UploadTarget("https://storage.test/put", Instant.parse("2030-01-01T00:00:00Z")));
        Mockito.when(storage.viewUrl(any())).thenReturn(
                new PhotoStorage.UploadTarget("https://storage.test/view", Instant.parse("2030-01-01T00:00:00Z")));
        Mockito.when(storage.confirmUpload(any(), any(), Mockito.anyLong())).thenReturn(true);
        Mockito.when(push.send(any(), any(), any())).thenReturn(PushProvider.Result.SENT);
    }

    @Test
    void specialistPaymentsPhotosAndJobsWorkOnBothShards() throws Exception {
        Company moving = company("almaty");
        Company staying = company("astana");
        String consumer = "c-" + UUID.randomUUID();
        move();

        ok(put("/api/v1/notifications/devices").with(client(consumer)).contentType("application/json")
                .content("{\"app\":\"client\",\"installationId\":\"" + UUID.randomUUID() + "\",\"platform\":\"android\",\"locale\":\"ru\","
                        + "\"token\":\"token-" + consumer + "\"}"));
        // The simulated provider gives a customer test cards on first sight, on the primary.
        ok(get("/api/v1/me/payment-methods").with(client(consumer)));
        drain();

        // A photo uploaded before the order starts on the primary and follows the order to its shard.
        String photo = json(ok(post("/api/v1/me/order-photos").with(client(consumer)).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":2048}"))).get("photo").get("id").asString();
        ok(post("/api/v1/me/order-photos/" + photo + "/confirm").with(client(consumer)));
        assertThat(rows(first, "order_photo", "id", photo)).isOne();
        String order = json(ok(book(moving, consumer, 10, ",\"photoIds\":[\"" + photo + "\"]"))).get("id").asString();
        assertThat(rows(second, "order_photo", "booking_id", order)).isOne();
        assertThat(rows(first, "order_photo", "id", photo)).isZero();
        ok(get("/api/v1/booking-requests/" + order + "/problem-photos/" + photo + "/view").with(client(consumer)));

        String job = "/api/v1/pro/jobs/" + order;
        ok(post("/api/v1/partner/booking-requests/" + order + "/confirm").with(business(moving)));
        ok(post("/api/v1/partner/booking-requests/" + order + "/assign").with(business(moving))
                .contentType("application/json").content("{\"specialistId\":\"" + moving.specialist() + "\"}"));
        for (String path : List.of("/me", "/jobs", "/schedule", "/reviews", "/disputes", "/notifications")) {
            ok(get("/api/v1/pro" + path).with(pro(moving)));
        }
        assertThat(ok(get("/api/v1/pro/jobs").with(pro(moving)))).contains(order);
        ok(post(job + "/call").with(pro(moving)));
        // The device check asks the specialist's shard, although devices are written on the primary.
        ok(put("/api/v1/notifications/devices").with(jwt().jwt(j -> j.subject(moving.pro())
                        .claim("azp", "zangar-pro")).authorities(new SimpleGrantedAuthority("ROLE_pro"))).contentType("application/json")
                .content("{\"app\":\"pro\",\"installationId\":\"" + UUID.randomUUID() + "\",\"platform\":\"android\","
                        + "\"locale\":\"ru\",\"token\":\"token-" + UUID.randomUUID() + "\"}"));
        ok(post(job + "/reschedule-request").with(pro(moving)).contentType("application/json")
                .content("{\"requestedSlot\":\"" + BookingApiTest.slot(5, 10) + "\"}"));
        for (String step : List.of("accept", "depart")) {
            ok(post(job + "/" + step).with(pro(moving)));
        }
        ok(put(job + "/location").with(pro(moving)).contentType("application/json")
                .content("{\"latitude\":43.24,\"longitude\":76.89}"));
        ok(delete(job + "/location").with(pro(moving)));
        ok(post(job + "/arrive").with(pro(moving)));
        ok(post(job + "/start").with(pro(moving)));
        ok(put(job + "/master-comment").with(pro(moving)).contentType("application/json")
                .content("{\"comment\":\"Done\"}"));
        String stage = json(ok(post(job + "/stages").with(pro(moving)).contentType("application/json")
                .content("{\"title\":\"Diagnostics\"}"))).get("id").asString();
        ok(patch(job + "/stages/" + stage).with(pro(moving)).contentType("application/json")
                .content("{\"status\":\"done\"}"));
        String estimate = json(ok(post(job + "/estimates").with(pro(moving)).contentType("application/json")
                .content("{\"kind\":\"estimate\",\"title\":\"Tap\",\"amountTenge\":15000}"))).get("id").asString();
        String jobPhoto = json(ok(post(job + "/photos").with(pro(moving)).contentType("application/json")
                .content("{\"kind\":\"before\",\"contentType\":\"image/jpeg\",\"sizeBytes\":10}")))
                .get("photo").get("id").asString();
        ok(post(job + "/photos/" + jobPhoto + "/confirm").with(pro(moving)));
        ok(get(job + "/photos/" + jobPhoto + "/view").with(pro(moving)));
        for (String path : List.of("/problem-photos", "/estimates", "/photos", "/work-report", "/chat", "/payment")) {
            ok(get(job + path).with(pro(moving)));
        }
        ok(post(job + "/chat/messages").with(pro(moving)).contentType("application/json")
                .content("{\"clientMessageId\":\"" + UUID.randomUUID() + "\",\"body\":\"On my way\"}"));
        ok(post("/api/v1/booking-requests/" + order + "/estimates/" + estimate + "/approve").with(client(consumer)));
        ok(get("/api/v1/pro/support-requests").with(pro(moving)));
        ok(post(job + "/problem").with(pro(moving)).contentType("application/json")
                .content("{\"reason\":\"need_part\",\"comment\":\"Need a part\"}"));
        assertThat(rows(second, "booking_event", "booking_id", order)).isPositive();
        ok(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(client(consumer))
                .contentType("application/json").content("{\"category\":\"order\",\"bookingId\":\"" + order
                        + "\",\"message\":\"Where is the master?\"}"));
        ok(post(job + "/complete").with(pro(moving)));
        ok(post("/api/v1/booking-requests/" + order + "/confirm-completion").with(client(consumer)));

        payByCallback(order, consumer);
        String reviewPhoto = json(ok(post("/api/v1/me/review-photos").with(client(consumer))
                .contentType("application/json").content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":2048}")))
                .get("photo").get("id").asString();
        ok(post("/api/v1/me/review-photos/" + reviewPhoto + "/confirm").with(client(consumer)));
        ok(post("/api/v1/booking-requests/" + order + "/review").with(client(consumer))
                .contentType("application/json")
                .content("{\"rating\":5,\"comment\":\"Good\",\"photoIds\":[\"" + reviewPhoto + "\"]}"));
        assertThat(rows(second, "review_photo", "id", reviewPhoto)).isOne();
        assertThat(rows(first, "review_photo", "id", reviewPhoto)).isZero();

        // The push worker delivers what the second shard queued.
        for (int i = 0; i < 200 && sent(second, consumer) == 0; i++) {
            Thread.sleep(250);
        }
        assertThat(sent(second, consumer)).as("%s devices=%s",
                second.queryForList("SELECT subject, status, attempts, event_key FROM notification_outbox"),
                second.queryForList("SELECT subject, app, token FROM notification_device")).isPositive();

        expiry(moving, staying, consumer);
        partitionsOnBothShards();
        assertThat(ok(get("/actuator/health"))).contains("UP");
    }

    private void payByCallback(String order, String consumer) throws Exception {
        String intent = json(ok(post("/api/v1/me/orders/" + order + "/payment-intents").with(client(consumer))
                .header("Idempotency-Key", "pay-" + order))).get("id").asString();
        ok(post("/api/v1/me/payments/" + intent + "/confirm").with(client(consumer))
                .contentType("application/json").content("{\"scenario\":\"pending\"}"));
        String body = "{\"eventId\":\"evt-" + intent + "\",\"type\":\"payment.succeeded\",\"providerRef\":\"mock_"
                + intent + "\",\"amountTenge\":15000,\"commissionTenge\":0}";
        assertThat(json(ok(callback(body))).get("status").asString()).isEqualTo("succeeded");
        assertThat(json(ok(callback(body))).get("status").asString()).isEqualTo("succeeded");
        assertThat(rows(second, "payment_settlement", "intent_id", intent)).isPositive();
        String unknown = body.replace("mock_" + intent, "mock_nothing");
        assertThat(mvc.perform(callback(unknown)).andReturn().getResponse().getStatus()).isEqualTo(404);
    }

    private static MockHttpServletRequestBuilder callback(String body) throws Exception {
        String time = Long.toString(Instant.now().getEpochSecond());
        Mac mac = Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec("test-webhook-secret".getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
        String signature = HexFormat.of()
                .formatHex(mac.doFinal((time + "." + body).getBytes(StandardCharsets.UTF_8)));
        return post("/api/v1/payments/webhooks/mock").contentType("application/json")
                .header("X-Zangar-Signature", "t=" + time + ",v1=" + signature).content(body);
    }

    private void expiry(Company moving, Company staying, String consumer) throws Exception {
        String there = json(ok(book(moving, consumer, 11, ""))).get("id").asString();
        String here = json(ok(book(staying, consumer, 12, ""))).get("id").asString();
        String late = "UPDATE booking_request SET created_at = now() - interval '2 hours', "
                + "decision_deadline_at = now() - interval '1 hour' WHERE id = ?";
        second.update(late, UUID.fromString(there));
        first.update(late, UUID.fromString(here));
        Object sweeper = context.getBean("decisionDeadlineSweeper");
        ReflectionTestUtils.invokeMethod(sweeper, "sweep");
        for (var check : List.of(List.of(second, there), List.of(first, here))) {
            assertThat(((JdbcTemplate) check.get(0)).queryForObject("SELECT status FROM booking_request WHERE id = ?",
                    String.class, UUID.fromString((String) check.get(1)))).isEqualTo("declined");
        }
    }

    private void partitionsOnBothShards() {
        String newest = "SELECT c.relname FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid "
                + "WHERE i.inhparent = 'booking_event'::regclass AND c.relname ~ '[0-9]' "
                + "ORDER BY c.relname DESC LIMIT 1";
        List<String> dropped = new ArrayList<>();
        for (JdbcTemplate shard : List.of(first, second)) {
            dropped.add(shard.queryForObject(newest, String.class));
            shard.execute("DROP TABLE " + dropped.getLast());
        }
        partitions.maintain();
        assertThat(first.queryForObject(newest, String.class)).isEqualTo(dropped.getFirst());
        assertThat(second.queryForObject(newest, String.class)).isEqualTo(dropped.getLast());
    }

    private void move() throws Exception {
        TablePlan plan = TablePlan.load(CLUSTER.owner, "home");
        new CityMigrator(CLUSTER.platform, connector, step -> { }).migrate(new CityMigrator.Request(plan,
                CityIds.of("almaty"), SECOND.logicalShard(), false, false));
        second.execute("SELECT home_replica_become_copy()");
        first.execute("SELECT home_replica_register('home-2')");
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        Thread.sleep(400);
        drain();
    }

    private void drain() {
        while (sync.send("home-2") > 0) {
            assertThat(first.queryForObject("SELECT count(*) FROM home_replica_queue", Integer.class))
                    .isLessThan(100_000);
        }
    }

    private Company company(String city) throws Exception {
        String uid = UUID.randomUUID().toString().substring(0, 8);
        String business = "biz-" + uid;
        String pro = "pro-" + uid;
        String partner = json(ok(post("/api/v1/control/partners").with(BookingApiTest.control())
                .contentType("application/json")
                .content("{\"name\":\"M " + uid + "\",\"memberSubject\":\"" + business + "\"}"))).get("id").asString();
        first.update("UPDATE partner SET city = ? WHERE id = ?", city, UUID.fromString(partner));
        String specialist = json(ok(post("/api/v1/control/partners/" + partner + "/specialists")
                .with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"Master\",\"memberSubject\":\"" + pro + "\"}"))).get("id").asString();
        String service = json(ok(post("/api/v1/partner/services").with(BookingApiTest.as(business, "business"))
                .contentType("application/json")
                .content("{\"city\":\"" + city + "\",\"title\":\"Tap\",\"summary\":\"Swap\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":6000,"
                        + "\"masterName\":\"Almat\",\"workStart\":\"09:00\",\"workEnd\":\"21:00\","
                        + "\"slotMinutes\":60}"))).get("id").asString();
        return new Company(business, pro, specialist, service);
    }

    private MockHttpServletRequestBuilder book(Company company, String consumer, int hour, String extra) {
        return post("/api/v1/booking-requests").with(client(consumer))
                .header("Idempotency-Key", "key-" + UUID.randomUUID()).contentType("application/json")
                .content("{\"serviceId\":\"" + company.service() + "\",\"slot\":\"" + BookingApiTest.slot(3, hour)
                        + "\",\"street\":\"Abay 1\",\"apartment\":\"1\"" + extra + "}");
    }

    private static RequestPostProcessor business(Company company) {
        return BookingApiTest.as(company.business(), "business");
    }

    private static RequestPostProcessor pro(Company company) {
        return BookingApiTest.as(company.pro(), "pro");
    }

    private static RequestPostProcessor client(String subject) {
        return jwt().jwt(j -> j.subject(subject).claim("azp", "zangar-client"))
                .authorities(new SimpleGrantedAuthority("ROLE_consumer"));
    }

    private String ok(MockHttpServletRequestBuilder request) throws Exception {
        var result = mvc.perform(request).andReturn();
        var response = result.getResponse();
        assertThat(response.getStatus()).as("%s %s %s %s", result.getRequest().getMethod(),
                        result.getRequest().getRequestURI(), response.getContentAsString(),
                        String.valueOf(result.getResolvedException()))
                .isBetween(200, 299);
        return response.getContentAsString();
    }

    private static JsonNode json(String body) {
        return BookingApiTest.JSON.readTree(body);
    }

    private static int rows(JdbcTemplate db, String table, String column, String value) {
        return db.queryForObject("SELECT count(*) FROM " + table + " WHERE " + column + " = ?", Integer.class,
                UUID.fromString(value));
    }

    private static int sent(JdbcTemplate db, String consumer) {
        return db.queryForObject("SELECT count(*) FROM notification_outbox WHERE subject = ? AND status = 'accepted'",
                Integer.class, consumer);
    }
}
