package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.application.PartnerLeadModels.FunnelRow;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.Lead;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LeadFilter;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LeadInput;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LeadSummary;
import com.zangar.homeservices.marketing.domain.PartnerFunnel.Stage;
import com.zangar.homeservices.web.ControlPage;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Types;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class PartnerLeadRepository {
    private static final String FILTER = """
             FROM mkt_partner_lead WHERE (:stage::text IS NULL OR stage = :stage)
              AND (:direction::text IS NULL OR direction = :direction) AND (:city::text IS NULL OR city = :city)
              AND (:source::text IS NULL OR source = :source) AND (:manager::text IS NULL OR manager_subject = :manager)
              AND (:dueBy::date IS NULL OR next_action_due <= :dueBy)
              AND (NOT :retentionDue OR (erased_at IS NULL AND retention_until <= current_date))""";

    private final JdbcClient jdbc;

    PartnerLeadRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean cityExists(String slug) {
        return jdbc.sql("SELECT count(*) FROM city WHERE slug = :s").param("s", slug).query(Long.class).single() > 0;
    }

    public UUID insert(LeadInput in, String manager, LocalDate retention, String actor) {
        return bind(jdbc.sql("""
                INSERT INTO mkt_partner_lead (lead_type, direction, city, source, manager_subject, organisation_name, contact_name,
                    contact_phone, contact_email, consent_note, next_action, next_action_due, retention_until, created_by)
                VALUES (:type, :direction, :city, :source, :manager, :organisation, :name, :phone, :email, :consent,
                    :next, :due, :retention, :actor) RETURNING id"""), in, manager, retention)
                .param("actor", actor).query(UUID.class).single();
    }

    public void update(UUID id, LeadInput in, String manager, LocalDate retention) {
        bind(jdbc.sql("""
                UPDATE mkt_partner_lead SET lead_type = :type, direction = :direction, city = :city, source = :source,
                    manager_subject = :manager, organisation_name = :organisation, contact_name = :name, contact_phone = :phone,
                    contact_email = :email, consent_note = :consent, next_action = :next, next_action_due = :due,
                    retention_until = :retention, updated_at = current_timestamp WHERE id = :id"""), in, manager, retention)
                .param("id", id).update();
    }

    private static JdbcClient.StatementSpec bind(JdbcClient.StatementSpec sql, LeadInput in, String manager, LocalDate retention) {
        return sql.param("type", in.type()).param("direction", in.direction()).param("city", in.city())
                .param("source", in.source()).param("manager", manager)
                .param("organisation", in.organisationName(), Types.VARCHAR).param("name", in.contactName())
                .param("phone", in.contactPhone(), Types.VARCHAR).param("email", in.contactEmail(), Types.VARCHAR)
                .param("consent", in.consentNote()).param("next", in.nextAction(), Types.VARCHAR)
                .param("due", in.nextActionDue(), Types.DATE).param("retention", retention);
    }

    public Optional<Lead> find(UUID id, boolean lock) {
        return jdbc.sql("SELECT * FROM mkt_partner_lead WHERE id = :id" + (lock ? " FOR UPDATE" : ""))
                .param("id", id).query((rs, n) -> lead(rs)).optional();
    }

    public ControlPage<LeadSummary> page(LeadFilter f, int limit, int offset) {
        long total = filtered("SELECT count(*)" + FILTER, f).query(Long.class).single();
        List<LeadSummary> items = filtered("SELECT *" + FILTER + " ORDER BY created_at DESC, id LIMIT :limit OFFSET :offset", f)
                .param("limit", limit).param("offset", offset).query((rs, n) -> summary(lead(rs))).list();
        return new ControlPage<>(total, items);
    }

    private JdbcClient.StatementSpec filtered(String sql, LeadFilter f) {
        return jdbc.sql(sql).param("stage", f.stage() == null ? null : f.stage().name(), Types.VARCHAR)
                .param("direction", f.direction(), Types.VARCHAR).param("city", f.city(), Types.VARCHAR)
                .param("source", f.source(), Types.VARCHAR).param("manager", f.managerSubject(), Types.VARCHAR)
                .param("dueBy", f.dueBy(), Types.DATE).param("retentionDue", f.retentionDue());
    }

    public void move(UUID id, Stage from, Stage to, String lostReason) {
        jdbc.sql("UPDATE mkt_partner_lead SET stage = :to, lost_reason = :reason, lost_from_stage = :lostFrom, "
                + "updated_at = current_timestamp WHERE id = :id").param("to", to.name()).param("reason", lostReason, Types.VARCHAR)
                .param("lostFrom", to == Stage.LOST ? from.name() : null, Types.VARCHAR).param("id", id).update();
    }

    public void link(UUID id, UUID applicationId, UUID partnerId) {
        jdbc.sql("UPDATE mkt_partner_lead SET application_id = :a, partner_id = :p, updated_at = current_timestamp WHERE id = :id")
                .param("a", applicationId, Types.OTHER).param("p", partnerId, Types.OTHER).param("id", id).update();
    }

    public boolean linkedElsewhere(UUID id, UUID applicationId, UUID partnerId) {
        return jdbc.sql("SELECT count(*) FROM mkt_partner_lead WHERE id <> :id AND (application_id = :a OR partner_id = :p)")
                .param("id", id).param("a", applicationId, Types.OTHER).param("p", partnerId, Types.OTHER)
                .query(Long.class).single() > 0;
    }

    /** Anonymises: everything that identifies a person or their company goes, the counting attributes stay. */
    public void erase(UUID id, String actor) {
        jdbc.sql("""
                UPDATE mkt_partner_lead SET organisation_name = NULL, contact_name = NULL, contact_phone = NULL, contact_email = NULL,
                    consent_note = NULL, next_action = NULL, next_action_due = NULL, application_id = NULL, partner_id = NULL,
                    erased_at = current_timestamp, erased_by = :actor, updated_at = current_timestamp
                WHERE id = :id AND erased_at IS NULL""").param("actor", actor).param("id", id).update();
    }

    public List<UUID> retentionExpired(int limit) {
        return jdbc.sql("SELECT id FROM mkt_partner_lead WHERE erased_at IS NULL AND retention_until < current_date "
                + "ORDER BY retention_until, id LIMIT :limit FOR UPDATE SKIP LOCKED").param("limit", limit).query(UUID.class).list();
    }

    private static final String UNPROCESSED = """
             FROM mkt_partner_lead l WHERE l.erased_at IS NULL AND l.stage = 'NEW_LEAD' AND l.application_id IS NULL
              AND l.partner_id IS NULL
              AND (l.next_action_due IS NULL OR l.next_action_due < current_date)
              AND NOT EXISTS (SELECT 1 FROM mkt_partner_contact_event c WHERE c.lead_id = l.id)
              AND NOT EXISTS (SELECT 1 FROM mkt_partner_stage_event s WHERE s.lead_id = l.id AND s.to_stage <> 'NEW_LEAD')""";

    /** Unprocessed leads entered before {@code cutoff}, locked until the caller's transaction ends. */
    public List<UUID> unprocessedBefore(OffsetDateTime cutoff, int limit) {
        return jdbc.sql("SELECT l.id " + UNPROCESSED + " AND l.created_at < :cutoff ORDER BY l.created_at, l.id LIMIT :limit "
                + "FOR UPDATE OF l SKIP LOCKED").param("cutoff", cutoff).param("limit", limit).query(UUID.class).list();
    }

    public long countUnprocessedBefore(OffsetDateTime cutoff) {
        return jdbc.sql("SELECT count(*) " + UNPROCESSED + " AND l.created_at < :cutoff").param("cutoff", cutoff)
                .query(Long.class).single();
    }

    public Optional<OffsetDateTime> oldestUnprocessed() {
        return jdbc.sql("SELECT min(l.created_at) " + UNPROCESSED + " HAVING count(*) > 0")
                .query((rs, n) -> rs.getObject(1, OffsetDateTime.class)).optional();
    }

    /** Removes the lead with its history (no personal data there, but a deleted lead leaves nothing behind). */
    public void delete(UUID id) {
        jdbc.sql("SELECT set_config('zangar.partner_lead_purge', :id, true)").param("id", id.toString()).query(String.class).single();
        for (String sql : List.of("DELETE FROM mkt_partner_contact_event WHERE lead_id = :id",
                "DELETE FROM mkt_partner_stage_event WHERE lead_id = :id", "DELETE FROM mkt_partner_lead WHERE id = :id")) {
            jdbc.sql(sql).param("id", id).update();
        }
    }

    public List<FunnelRow> funnel(String direction, String city, String source, OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql("""
                SELECT source, city, stage, lost_from_stage, lost_reason, count(*) AS n FROM mkt_partner_lead
                WHERE (:direction::text IS NULL OR direction = :direction) AND (:city::text IS NULL OR city = :city)
                  AND (:source::text IS NULL OR source = :source)
                  AND (:from::timestamptz IS NULL OR created_at >= :from) AND (:to::timestamptz IS NULL OR created_at < :to)
                GROUP BY source, city, stage, lost_from_stage, lost_reason ORDER BY source, city""")
                .param("direction", direction, Types.VARCHAR).param("city", city, Types.VARCHAR)
                .param("source", source, Types.VARCHAR).param("from", from, Types.TIMESTAMP_WITH_TIMEZONE)
                .param("to", to, Types.TIMESTAMP_WITH_TIMEZONE)
                .query((rs, n) -> new FunnelRow(rs.getString("source"), rs.getString("city"), Stage.valueOf(rs.getString("stage")),
                        stage(rs.getString("lost_from_stage")), rs.getString("lost_reason"), rs.getLong("n"))).list();
    }

    private static Stage stage(String value) {
        return value == null ? null : Stage.valueOf(value);
    }

    private static Lead lead(ResultSet rs) throws SQLException {
        return new Lead(rs.getObject("id", UUID.class), rs.getString("lead_type"), rs.getString("direction"), rs.getString("city"),
                rs.getString("source"), rs.getString("manager_subject"), Stage.valueOf(rs.getString("stage")),
                rs.getString("lost_reason"), rs.getString("organisation_name"), rs.getString("contact_name"),
                rs.getString("contact_phone"), rs.getString("contact_email"), rs.getString("consent_note"),
                rs.getString("next_action"), rs.getObject("next_action_due", LocalDate.class),
                rs.getObject("retention_until", LocalDate.class), rs.getObject("application_id", UUID.class),
                rs.getObject("partner_id", UUID.class), rs.getObject("created_at", OffsetDateTime.class),
                rs.getObject("updated_at", OffsetDateTime.class), rs.getObject("erased_at", OffsetDateTime.class));
    }

    private static LeadSummary summary(Lead l) {
        return new LeadSummary(l.id(), l.type(), l.direction(), l.city(), l.source(), l.managerSubject(), l.stage(),
                l.organisationName(), l.contactName(), l.nextAction(), l.nextActionDue(), l.retentionUntil(),
                l.erasedAt() != null, l.createdAt());
    }
}
