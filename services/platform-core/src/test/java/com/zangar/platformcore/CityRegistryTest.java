package com.zangar.platformcore;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.globaldata.Json;
import com.zangar.globaldata.consumer.ProjectionSync;
import com.zangar.platformcore.cities.domain.City;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.node.ObjectNode;

class CityRegistryTest extends ModuleTest {
    private static ObjectNode details(String name, String zone) {
        return Json.MAPPER.createObjectNode().put("nameRu", name).put("nameKk", name).put("nameEn", name)
                .put("timeZone", zone).put("active", true);
    }

    private static Map<String, Object> newCity(String slug, ObjectNode details) {
        return Map.of("slug", slug, "details", details);
    }

    @Test
    void theCityKeyIsTheOneOfTheShardRegistryAndTheDomains() throws Exception {
        String id = ok("POST", "cities", newCity("almaty", details("Almaty", "Asia/Almaty"))).path("city").path("id")
                .asString();
        assertThat(id).isEqualTo(City.idOf("almaty").toString())
                .isEqualTo(core.queryForObject("SELECT public.city_id_of('almaty')::text", String.class))
                .isEqualTo(domain("home").queryForObject("SELECT id::text FROM city WHERE slug = 'almaty'",
                        String.class));
        // An operator registers the same city for routing under the same id; the registry constraint accepts it.
        core.execute("INSERT INTO public.country VALUES (gen_random_uuid(), 'KZ', 'Kazakhstan') "
                + "ON CONFLICT DO NOTHING");
        core.execute("INSERT INTO public.region SELECT gen_random_uuid(), id, 'ala', 'Almaty' FROM public.country "
                + "ON CONFLICT DO NOTHING");
        core.update("INSERT INTO public.city (id, region_id, slug, name) SELECT ?::uuid, id, 'almaty', 'Almaty' "
                + "FROM public.region LIMIT 1 ON CONFLICT DO NOTHING", id);
        // The runtime role of the registry's neighbour has no way into it.
        JdbcTemplate app = new JdbcTemplate(Environment.source("platform_db", "platform_core_app"));
        assertThatThrownBy(() -> app.queryForList("SELECT * FROM public.city")).hasMessageContaining("denied");
    }

    @Test
    void onlyNamedAdminsChangeTheDirectory() throws Exception {
        Map<String, Object> city = newCity("astana", details("Astana", "Asia/Almaty"));
        String path = "/api/v1/control/cities";
        assertThat(call("GET", path, null, null).status()).isEqualTo(401);
        assertThat(call("GET", path, Environment.token(CONTROL, "admin", List.of("business")), null).status())
                .isEqualTo(403);
        assertThat(call("GET", path, Environment.serviceToken("svc-home"), null).status()).isEqualTo(401);
        assertThat(call("GET", path, operator(), null).status()).isEqualTo(200);
        assertThat(call("POST", path, operator(), city).status()).isEqualTo(403);
        Map<String, Object> export = Map.of("source", "home", "count", 0, "checksum", "", "rows", List.of());
        assertThat(call("POST", "/api/v1/control/city-imports", operator(), export).status()).isEqualTo(403);
        assertThat(ok("POST", "cities", city).path("version").asInt()).isEqualTo(1);
        assertThat(refused("POST", "cities", city, 409)).isEqualTo("city_exists");
    }

    @Test
    void invalidEntriesAreRefusedAndAnOutdatedEditIsNotApplied() throws Exception {
        for (Object bad : List.of(newCity("Almaty", details("A", "Asia/Almaty")),
                newCity("almaty", details("A", "Mars/Base")), newCity("almaty", details(" ", "Asia/Almaty")),
                newCity("almaty", details("A", "Asia/Almaty").put("regionId", UUID.randomUUID().toString())),
                Map.of("slug", "almaty", "details", details("A", "Asia/Almaty").set("bounds",
                        Json.parse("{\"south\":2,\"west\":1,\"north\":1,\"east\":2}"))),
                Map.of("slug", "almaty"))) {
            assertThat(refused("POST", "cities", bad, 400)).isEqualTo("validation_failed");
        }
        String id = ok("POST", "cities", newCity("almaty", details("Almaty", "Asia/Almaty"))).path("city")
                .path("id").asString();
        Map<String, Object> edit = Map.of("version", 1, "details", details("Alma-Ata", "Asia/Almaty"));
        assertThat(ok("PUT", "cities/" + id, edit).path("version").asInt()).isEqualTo(2);
        assertThat(refused("PUT", "cities/" + id, edit, 409)).isEqualTo("stale_version");
        assertThat(ok("GET", "cities/" + id + "/audit", null).values().stream().map(e -> e.path("action").asString()))
                .containsExactly("city.create", "city.update");
        assertThatThrownBy(() -> core.update("DELETE FROM core.city_audit")).hasMessageContaining("append-only");
        assertThatThrownBy(() -> core.update("UPDATE core.geo_city SET slug = 'other'"))
                .hasMessageContaining("immutable");
    }

    @Test
    void domainsProjectTheDirectoryAndRebuildItAfterDamage() throws Exception {
        ObjectNode region = Json.MAPPER.createObjectNode().put("countryCode", "KZ").put("code", "almaty-region")
                .put("nameRu", "R").put("nameKk", "R").put("nameEn", "Region").put("version", 0);
        String regionId = ok("POST", "regions", region).path("id").asString();
        String id = ok("POST", "cities", newCity("almaty",
                details("Almaty", "Asia/Almaty").put("regionId", regionId))).path("city").path("id").asString();
        ok("POST", "cities", newCity("astana", details("Astana", "Asia/Almaty")));
        ProjectionSync sync = projection("cities", "svc-home");
        assertThat(sync.pull()).isEqualTo(2);
        assertThat(copy("cities")).hasSize(2).anySatisfy(state -> assertThat(state)
                .contains("\"slug\":\"almaty\"", "\"timeZone\":\"Asia/Almaty\"", "\"nameEn\":\"Region\""));

        ok("PUT", "regions/" + regionId, region.put("nameEn", "Renamed").put("version", 1));
        ok("PUT", "cities/" + id, Map.of("version", 1,
                "details", details("Almaty", "Asia/Almaty").put("active", false).put("regionId", regionId)));
        sync.pull();
        assertThat(copy("cities")).anySatisfy(state -> assertThat(state)
                .contains("\"active\":false", "Renamed"));

        new JdbcTemplate(Environment.source("domain_db", Environment.POSTGRES.getUsername()))
                .update("DELETE FROM cities_copy");
        sync.resync();
        sync.pull();
        assertThat(copy("cities")).hasSize(2);
        assertThat(call("GET", "/internal/v1/streams/cities/changes", Environment.serviceToken("svc-beauty"), null)
                .status()).isEqualTo(200);
        assertThat(call("GET", "/internal/v1/streams/cities/changes", Environment.serviceToken("svc-other"), null)
                .status()).isEqualTo(403);
    }

    @Test
    void theHomeDirectoryIsImportedReconciledAndRolledBack() throws Exception {
        String export = export("home_db", "export-home-cities.sql", "time_zone=Asia/Almaty");
        int rows = domain("home").queryForObject("SELECT count(*) FROM city", Integer.class);
        JsonNode report = ok("POST", "city-imports", export);
        assertThat(report.path("created").asInt()).isEqualTo(rows).isGreaterThan(1);
        assertThat(core.queryForList("SELECT id::text FROM core.geo_city ORDER BY 1", String.class)).isEqualTo(
                domain("home").queryForList("SELECT id::text FROM city ORDER BY 1", String.class));

        long published = head();
        JsonNode again = ok("POST", "city-imports", export);
        assertThat(again.path("unchanged").asInt()).isEqualTo(rows);
        assertThat(head()).isEqualTo(published);

        // Control owns what it has edited: the import keeps it and verification names it.
        String astana = City.idOf("astana").toString();
        ok("PUT", "cities/" + astana, Map.of("version", 1, "details", details("Edited", "Asia/Almaty")));
        assertThat(ok("POST", "city-imports", export).path("kept").asInt()).isEqualTo(1);
        JsonNode difference = ok("POST", "city-imports/verify", export);
        assertThat(difference.path("matching").asInt()).isEqualTo(rows - 1);
        assertThat(difference.path("different").values().stream().map(JsonNode::asString))
                .containsExactly("astana");

        String batch = report.path("importId").asString();
        JsonNode rollback = ok("POST", "city-imports/" + batch + "/rollback", null);
        assertThat(rollback.path("reverted").asInt()).isEqualTo(rows - 1);
        assertThat(rollback.path("kept").asInt()).isEqualTo(1);
        assertThat(ok("POST", "city-imports/" + batch + "/rollback", null).path("reverted").asInt()).isZero();
        ProjectionSync sync = projection("cities", "svc-home");
        sync.pull();
        assertThat(copy("cities")).singleElement().asString().contains("Edited");

        assertThat(ok("POST", "city-imports", export).path("created").asInt()).isEqualTo(rows - 1);
        sync.pull();
        assertThat(copy("cities")).hasSize(rows);
    }

    @Test
    void anExportThatDoesNotMatchItsCountOrChecksumWritesNothing() throws Exception {
        ObjectNode export = (ObjectNode) Json.parse(export("home_db", "export-home-cities.sql",
                "time_zone=Asia/Almaty"));
        String tampered = export.toString().replace("Astana", "Tampered");
        assertThat(refused("POST", "city-imports", tampered, 400)).isEqualTo("validation_failed");
        assertThat(refused("POST", "city-imports", export.put("count", export.path("count").asInt() + 1), 400))
                .isEqualTo("validation_failed");
        assertThat(core.queryForObject("SELECT count(*) FROM core.geo_city", Integer.class)).isZero();
        assertThat(core.queryForObject("SELECT count(*) FROM core.city_import", Integer.class)).isZero();
    }

    private long head() {
        return core.queryForObject("SELECT coalesce(max(head), 0) FROM core.global_stream WHERE stream = 'cities'",
                Long.class);
    }
}
