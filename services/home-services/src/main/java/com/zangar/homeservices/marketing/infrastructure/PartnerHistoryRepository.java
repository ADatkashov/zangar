package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.application.PartnerLeadModels.ContactEvent;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.StageEvent;
import com.zangar.homeservices.marketing.domain.PartnerFunnel.Stage;
import java.sql.Types;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Append-only stage and contact history: codes and operator subjects only. */
@Repository
public class PartnerHistoryRepository {
    private final JdbcClient jdbc;

    PartnerHistoryRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void stage(UUID leadId, Stage from, Stage to, String lostReason, String actor) {
        jdbc.sql("INSERT INTO mkt_partner_stage_event (lead_id, from_stage, to_stage, lost_reason, actor) "
                + "VALUES (:lead, :from, :to, :reason, :actor)").param("lead", leadId)
                .param("from", from == null ? null : from.name(), Types.VARCHAR).param("to", to.name())
                .param("reason", lostReason, Types.VARCHAR).param("actor", actor).update();
    }

    public void contact(UUID leadId, String channel, String outcome, String actor) {
        jdbc.sql("INSERT INTO mkt_partner_contact_event (lead_id, channel, outcome, actor) VALUES (:lead, :channel, :outcome, :actor)")
                .param("lead", leadId).param("channel", channel).param("outcome", outcome).param("actor", actor).update();
    }

    public List<StageEvent> stages(UUID leadId) {
        return jdbc.sql("SELECT * FROM mkt_partner_stage_event WHERE lead_id = :lead ORDER BY id").param("lead", leadId)
                .query((rs, n) -> new StageEvent(rs.getString("from_stage") == null ? null : Stage.valueOf(rs.getString("from_stage")),
                        Stage.valueOf(rs.getString("to_stage")), rs.getString("lost_reason"), rs.getString("actor"),
                        rs.getObject("occurred_at", OffsetDateTime.class))).list();
    }

    public List<ContactEvent> contacts(UUID leadId) {
        return jdbc.sql("SELECT * FROM mkt_partner_contact_event WHERE lead_id = :lead ORDER BY id").param("lead", leadId)
                .query((rs, n) -> new ContactEvent(rs.getString("channel"), rs.getString("outcome"), rs.getString("actor"),
                        rs.getObject("occurred_at", OffsetDateTime.class))).list();
    }
}
