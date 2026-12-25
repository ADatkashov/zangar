package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.application.DirectPaymentViews.MethodOption;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.Collector;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.MethodSetting;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** A company's accepted direct payment methods, its collectors and the audit of both. */
@Repository
public class PaymentSettingsRepository {
    private final JdbcClient jdbc;

    public PaymentSettingsRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** What the business accepts; a business that never configured anything accepts cash. */
    public List<MethodOption> enabledMethods(UUID partner) {
        boolean configured = jdbc.sql("SELECT count(*) FROM partner_payment_method WHERE partner_id = :p")
                .param("p", partner).query(Long.class).single() > 0;
        if (!configured) return List.of(new MethodOption("cash", null));
        return jdbc.sql("""
                        SELECT kind, instructions FROM partner_payment_method WHERE partner_id = :p AND enabled
                        ORDER BY array_position(ARRAY['kaspi_qr','remote','cash','card_pos','other'], kind)
                        """)
                .param("p", partner).query((rs, n) -> new MethodOption(rs.getString(1), rs.getString(2))).list();
    }

    public List<MethodSetting> storedMethods(UUID partner) {
        return jdbc.sql("SELECT kind, enabled, instructions FROM partner_payment_method WHERE partner_id = :p").param("p", partner)
                .query((rs, n) -> new MethodSetting(rs.getString(1), rs.getBoolean(2), rs.getString(3))).list();
    }

    public List<Collector> collectors(UUID partner) {
        return jdbc.sql("""
                        SELECT s.id, s.name, s.subject IS NOT NULL AS linked, c.specialist_id IS NOT NULL AS can_confirm
                        FROM specialist s LEFT JOIN payment_collector c ON c.specialist_id = s.id AND c.partner_id = s.partner_id
                        WHERE s.partner_id = :p AND s.active ORDER BY s.name, s.id
                        """)
                .param("p", partner)
                .query((rs, n) -> new Collector(rs.getObject(1, UUID.class), rs.getString(2), rs.getBoolean(3), rs.getBoolean(4))).list();
    }

    public void lockPartner(UUID partner) {
        jdbc.sql("SELECT id FROM partner WHERE id = :p FOR UPDATE").param("p", partner).query(UUID.class).single();
    }

    public void saveMethod(UUID partner, String actor, String kind, boolean enabled, String instructions) {
        jdbc.sql("""
                        INSERT INTO partner_payment_method(partner_id, kind, enabled, instructions, updated_by)
                        VALUES (:p, :k, :e, :i, :a)
                        ON CONFLICT (partner_id, kind) DO UPDATE SET enabled = excluded.enabled,
                            instructions = excluded.instructions, updated_by = excluded.updated_by, updated_at = current_timestamp
                        """)
                .param("p", partner).param("k", kind).param("e", enabled).param("i", instructions).param("a", actor).update();
    }

    public void lockSpecialist(UUID partner, UUID specialist) {
        jdbc.sql("SELECT id FROM specialist WHERE id = :s AND partner_id = :p AND active FOR UPDATE").param("s", specialist).param("p", partner)
                .query(UUID.class).optional().orElseThrow(() -> notFound("specialist_not_found", "Specialist not found"));
    }

    /** Returns the number of rows changed: 0 when the grant already was as asked. */
    public int setCollector(UUID partner, String actor, UUID specialist, boolean canConfirm) {
        return canConfirm
                ? jdbc.sql("INSERT INTO payment_collector(specialist_id, partner_id, granted_by) VALUES (:s, :p, :a) ON CONFLICT DO NOTHING")
                        .param("s", specialist).param("p", partner).param("a", actor).update()
                : jdbc.sql("DELETE FROM payment_collector WHERE specialist_id = :s AND partner_id = :p")
                        .param("s", specialist).param("p", partner).update();
    }

    public void audit(UUID partner, String actor, String action, String target) {
        jdbc.sql("""
                        INSERT INTO payment_settings_audit(partner_id, actor, action, detail)
                        VALUES (:p, :a, :ac, jsonb_build_object('target', CAST(:t AS text)))
                        """)
                .param("p", partner).param("a", actor).param("ac", action).param("t", target).update();
    }
}
