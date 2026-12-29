package com.zangar.homeservices;

import com.zangar.homeservices.catalog.application.BrowseViews.ServiceItem;
import com.zangar.homeservices.catalog.application.BrowseViews.ServicePage;
import com.zangar.homeservices.catalog.domain.ServiceSort;
import com.zangar.homeservices.catalog.infrastructure.CatalogBrowseRepository;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.UnaryOperator;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestInstance;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;
import static org.assertj.core.api.Assertions.assertThat;

/**
 * Service search ranks first and reads rating, image and price for the returned page only. This compares it, page by page,
 * with the previous single-level query (kept here verbatim) on data full of ties.
 */
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class CatalogServiceSearchEquivalenceTest extends IntegrationBase {
    private static final String SUBJECT = "eq-consumer-1";

    // No Spring Boot application here: one more cached application context would only cost the suite memory.
    private AnnotationConfigApplicationContext context;
    private SingleConnectionDataSource dataSource;
    private CatalogBrowseRepository repo;
    private JdbcClient jdbc;

    @AfterAll void close() {
        context.close();
        dataSource.destroy();
    }

    /** One statement batch, so that the replication role applies to the inserts and is reset on the same connection. */
    @BeforeAll void seed() {
        String url = isolatedDatabase("search_equivalence");
        // As in application.yml: the concurrent index builds would otherwise wait for Flyway's own transactional lock.
        Flyway.configure().dataSource(url, dbUser(), dbPassword())
                .configuration(Map.of("flyway.postgresql.transactional.lock", "false")).load().migrate();
        dataSource = new SingleConnectionDataSource(url, dbUser(), dbPassword(), true);
        jdbc = JdbcClient.create(dataSource);
        context = new AnnotationConfigApplicationContext();
        context.registerBean(JdbcClient.class, () -> jdbc);
        context.register(CatalogBrowseRepository.class);
        context.refresh();
        repo = context.getBean(CatalogBrowseRepository.class);
        new JdbcTemplate(dataSource).execute("""
                SET session_replication_role = replica;
                INSERT INTO partner (id, name, city)
                SELECT md5('eq-partner-'||i)::uuid, 'Partner '||i, 'almaty' FROM generate_series(1, 5) i;
                INSERT INTO service_category (id, slug, title_ru, title_kk, title_en, active, cities)
                VALUES (md5('eq-off')::uuid, 'eq-off', 'Off', 'Off', 'Off', false, NULL),
                       (md5('eq-astana')::uuid, 'eq-astana', 'Astana', 'Astana', 'Astana', true, ARRAY['astana']),
                       (md5('eq-both')::uuid, 'eq-both', 'Both', 'Both', 'Both', true, ARRAY['almaty','astana']);
                INSERT INTO service_offer (id, partner_id, city, title, title_kk, summary, summary_en, price_from, price_type,
                        master_name, category_id, active, featured, created_at, image_key)
                SELECT md5('eq-offer-'||i)::uuid, md5('eq-partner-'||(1 + i % 5))::uuid,
                       CASE WHEN i % 10 = 9 THEN 'astana' ELSE 'almaty' END,
                       (ARRAY['Cleaning','Plumber','Repair'])[1 + i % 3]||' '||i, CASE WHEN i % 4 = 0 THEN 'Tazalau '||i END,
                       'Summary '||(i % 6), CASE WHEN i % 5 = 0 THEN 'Deep wash' END,
                       1000 + (i % 4) * 500, CASE WHEN i % 3 = 0 THEN 'from' ELSE 'fixed' END, 'Master',
                       CASE i % 11 WHEN 0 THEN NULL WHEN 1 THEN md5('eq-off')::uuid WHEN 2 THEN md5('eq-astana')::uuid
                            WHEN 3 THEN md5('eq-both')::uuid ELSE (SELECT id FROM service_category WHERE slug = 'cleaning') END,
                       i % 17 <> 0, i % 13 = 0, timestamptz '2026-01-01' + (i % 3) * interval '1 day',
                       CASE WHEN i % 4 <> 0 THEN 'own-'||i END
                FROM generate_series(1, 150) i;
                INSERT INTO service_offer_image (id, offer_id, image_key, revision, sort_order, available)
                SELECT md5('eq-img-'||i||'-'||n)::uuid, md5('eq-offer-'||i)::uuid, 'img-'||i||'-'||n, substr(md5(n::text), 1, 12),
                       n % 2, NOT (n = 0 AND i % 6 = 0)
                FROM generate_series(1, 150) i, generate_series(0, 2) n WHERE i % 2 = 0;
                INSERT INTO home_special_offer (id, offer_id, percent, starts_at, ends_at, active, partner_agreement, created_by)
                SELECT md5('eq-special-'||i)::uuid, md5('eq-offer-'||i)::uuid, 10 + (i % 3) * 15,
                       current_timestamp - interval '1 day',
                       current_timestamp + CASE WHEN i % 4 = 0 THEN interval '-1 hour' ELSE interval '1 day' END,
                       i % 5 <> 0, 'agreed', 'test'
                FROM generate_series(1, 150) i WHERE i % 7 = 0;
                -- Offer i gets i % 6 orders, so demand ties are everywhere; some of them never count.
                CREATE TEMP TABLE eq_order AS
                SELECT i, n, md5('eq-book-'||i||'-'||n)::uuid AS id,
                       (ARRAY['completed','completed','completed','cancelled','declined','pending'])[1 + (i + n * 5) % 6] AS status
                FROM generate_series(1, 150) i, generate_series(1, 5) n WHERE n <= i % 6;
                INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, slot_minutes, street,
                        apartment, status, idempotency_key, price_from, price_type, currency, decision_deadline_at)
                SELECT id, md5('eq-offer-'||i)::uuid, md5('eq-partner-'||(1 + i % 5))::uuid, 'eq-buyer-'||n,
                       timestamptz '2027-01-01' + (i * 10 + n) * interval '1 hour', 60, 'Street', '1', status,
                       'eq-'||i||'-'||n, 1000, 'from', 'KZT', timestamptz '2035-01-01'
                FROM eq_order;
                -- Unpublished and foreign reviews must not count.
                INSERT INTO review (id, booking_id, consumer_subject, rating, published)
                SELECT md5('eq-review-'||i||'-'||n)::uuid, id, CASE WHEN (i + n) % 9 = 0 THEN 'someone-else' ELSE 'eq-buyer-'||n END,
                       3 + (i % 5 + n / 4) % 3, (i + n) % 7 <> 0
                FROM eq_order WHERE i % 4 <> 0;
                INSERT INTO user_favorite (subject, offer_id)
                SELECT 'eq-consumer-1', md5('eq-offer-'||i)::uuid FROM generate_series(1, 150) i WHERE i % 8 = 0;
                DROP TABLE eq_order;
                RESET session_replication_role;
                """);
    }

    private record Search(String language, String city, String query, UUID category, Integer min, Integer max, BigDecimal rating) {}

    @Test void everyOrderFilterAndPageMatchesThePreviousQuery() {
        UUID cleaning = jdbc.sql("SELECT id FROM service_category WHERE slug = 'cleaning'").query(UUID.class).single();
        List<Search> searches = List.of(
                new Search("ru", "almaty", "", null, null, null, null),
                new Search("kk", "almaty", "", cleaning, null, null, null),
                new Search("en", "almaty", "wash", null, null, null, null),
                new Search("ru", "almaty", "plumber", null, 900, 1900, null),
                new Search("ru", "almaty", "", null, null, null, new BigDecimal("4.0")),
                new Search("en", "almaty", "", cleaning, 800, null, new BigDecimal("3.5")),
                new Search("ru", "astana", "", null, null, null, null),
                new Search("ru", "almaty", "nothing matches this", null, null, null, null));
        int compared = 0;
        for (ServiceSort sort : ServiceSort.values()) {
            for (Search s : searches) {
                for (int size : new int[] {1, 7, 100}) {
                    List<ServiceItem> seen = new ArrayList<>();
                    for (int page = 0; ; page++) {
                        ServicePage expected = previous(sort, s, page, size);
                        ServicePage actual = repo.services(s.language, s.city, sort, SUBJECT, s.query, s.category, s.min, s.max,
                                s.rating, page, size, UnaryOperator.identity());
                        assertThat(actual).as("%s %s page %d size %d", sort, s, page, size).isEqualTo(expected);
                        seen.addAll(actual.items());
                        compared += actual.items().size();
                        if (!actual.hasMore() || (size == 1 && page == 30)) {
                            break;
                        }
                    }
                    assertThat(seen).extracting(ServiceItem::id).doesNotHaveDuplicates();
                }
            }
        }
        assertThat(compared).isGreaterThan(2000);
        // The comparison is only worth something if the data really has ratings, favorites, ties and discounts.
        ServicePage all = previous(ServiceSort.POPULAR, searches.get(0), 0, 100);
        assertThat(all.items()).extracting(ServiceItem::rating).containsNull().contains(new BigDecimal("3.0"), new BigDecimal("4.0"));
        assertThat(all.items()).extracting(ServiceItem::favorite).contains(true, false);
        assertThat(jdbc.sql("SELECT count(*) FROM service_offer o WHERE offer_price(o.id, o.price_type, o.price_from) <> o.price_from")
                .query(Long.class).single()).isPositive();
    }

    private static final Map<ServiceSort, String> PREVIOUS_ORDER = Map.of(
            ServiceSort.POPULAR, "o.featured DESC, demand DESC, o.created_at, o.id",
            ServiceSort.PRICE_ASC, "offer_price(o.id, o.price_type, o.price_from), o.created_at, o.id",
            ServiceSort.PRICE_DESC, "offer_price(o.id, o.price_type, o.price_from) DESC, o.created_at, o.id",
            ServiceSort.RATING, "rt.rating DESC NULLS LAST, coalesce(rt.n, 0) DESC, o.created_at, o.id");

    private ServicePage previous(ServiceSort sort, Search s, int page, int size) {
        String title = s.language.equals("ru") ? "o.title" : "coalesce(o.title_" + s.language + ", o.title)";
        String summary = s.language.equals("ru") ? "o.summary" : "coalesce(o.summary_" + s.language + ", o.summary)";
        String from = """
                FROM service_offer o
                LEFT JOIN service_category c ON c.id = o.category_id
                LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b
                    JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published
                    WHERE b.offer_id = o.id AND b.status = 'completed') rt ON true
                WHERE o.active AND o.city = :city
                  AND (CAST(:category AS uuid) IS NULL OR o.category_id = :category)
                  AND (o.category_id IS NULL OR (c.active AND (c.cities IS NULL OR :city = ANY(c.cities))))
                  AND (:query = '' OR strpos(lower(concat_ws(' ', o.title, o.title_kk, o.title_en, o.summary, o.summary_kk, o.summary_en)), lower(:query)) > 0)
                  AND (CAST(:minPrice AS integer) IS NULL OR offer_price(o.id, o.price_type, o.price_from) >= :minPrice)
                  AND (CAST(:maxPrice AS integer) IS NULL OR offer_price(o.id, o.price_type, o.price_from) <= :maxPrice)
                  AND (CAST(:minRating AS numeric) IS NULL OR rt.rating >= :minRating)
                """;
        long total = jdbc.sql("SELECT count(*) " + from)
                .param("city", s.city).param("category", s.category).param("query", s.query)
                .param("minPrice", s.min).param("maxPrice", s.max).param("minRating", s.rating)
                .query(Long.class).single();
        List<ServiceItem> rows = jdbc.sql("""
                SELECT o.id, %s AS title, %s AS summary, o.category_id, offer_price(o.id, o.price_type, o.price_from) AS price_from, o.price_type, o.currency,
                       coalesce((SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o.id AND g.available
                                 ORDER BY g.sort_order, g.id LIMIT 1), o.image_key) AS image_key,
                       rt.rating, coalesce(rt.n, 0) AS reviews,
                       EXISTS (SELECT 1 FROM user_favorite f WHERE f.subject = :s AND f.offer_id = o.id) AS favorite,
                       (SELECT count(*) FROM booking_request b WHERE b.offer_id = o.id AND b.status NOT IN ('declined', 'cancelled')) AS demand
                %s
                ORDER BY %s LIMIT :limit OFFSET :offset
                """.formatted(title, summary, from, PREVIOUS_ORDER.get(sort)))
                .param("s", SUBJECT).param("city", s.city).param("category", s.category).param("query", s.query)
                .param("minPrice", s.min).param("maxPrice", s.max).param("minRating", s.rating)
                .param("limit", size + 1).param("offset", (long) page * size)
                .query((rs, i) -> new ServiceItem(rs.getObject("id", UUID.class), rs.getString("title"), rs.getString("summary"),
                        rs.getObject("category_id", UUID.class), rs.getInt("price_from"), rs.getString("price_type"),
                        rs.getString("currency").trim(), i < size ? rs.getString("image_key") : null,
                        rs.getBigDecimal("rating"), rs.getLong("reviews"), rs.getBoolean("favorite"))).list();
        return new ServicePage(s.city, total, List.copyOf(rows.subList(0, Math.min(size, rows.size()))), rows.size() > size);
    }
}
