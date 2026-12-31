package com.zangar.homeservices;

import com.zangar.homeservices.marketing.application.PartnerRetentionSweeper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Retention with action=delete removes the unprocessed lead and its history; other history stays append-only. */
@SpringBootTest(properties = {"zangar.marketing.partner-retention.unprocessed-action=delete",
        "zangar.marketing.partner-retention.unprocessed-days=30"})
class MarketingPartnerRetentionDeleteTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("partner_purge");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
    }

    @Autowired JdbcClient jdbc;
    @Autowired PartnerRetentionSweeper sweeper;

    private String lead(int ageDays) {
        String id = jdbc.sql("""
                INSERT INTO mkt_partner_lead (lead_type, direction, city, source, manager_subject, contact_name, contact_phone,
                    consent_note, retention_until, created_by, created_at)
                VALUES ('individual_specialist', 'home-services', 'almaty', 'website', 'ctl', 'n', '+70000000', 'c',
                    current_date + 100, 'ctl', now() - make_interval(days => :age)) RETURNING id::text""")
                .param("age", ageDays).query(String.class).single();
        jdbc.sql("INSERT INTO mkt_partner_stage_event (lead_id, to_stage, actor) VALUES (:id::uuid, 'NEW_LEAD', 'ctl')")
                .param("id", id).update();
        return id;
    }

    private long count(String table, String column, String id) {
        return jdbc.sql("SELECT count(*) FROM " + table + " WHERE " + column + "::text = :id").param("id", id)
                .query(Long.class).single();
    }

    @Test void unprocessedLeadIsDeletedWithItsHistoryAndAudited() {
        String stale = lead(31);
        String recent = lead(29);
        sweeper.sweep();
        sweeper.sweep();
        assertThat(count("mkt_partner_lead", "id", stale)).isZero();
        assertThat(count("mkt_partner_stage_event", "lead_id", stale)).isZero();
        assertThat(count("mkt_partner_lead", "id", recent)).isEqualTo(1);
        assertThat(count("control_configuration_event", "resource_id", stale)).isEqualTo(1);
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM mkt_partner_stage_event").update())
                .isInstanceOf(DataAccessException.class);
        assertThat(sweeper.view().deletedTotal()).isEqualTo(1);
    }
}
