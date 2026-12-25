package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** Which methods a business accepts and which specialists may confirm receipt. Every change is audited. */
@Service
public class PaymentSettings {
    private static final List<String> KINDS = List.of("kaspi_qr", "remote", "cash", "card_pos", "other");

    public record MethodSetting(String kind, boolean enabled, String instructions) {}

    record Collector(UUID specialistId, String name, boolean linked, boolean canConfirm) {}

    public record View(String mode, int commissionBps, boolean canEdit, List<MethodSetting> methods, List<Collector> collectors) {}

    private final JdbcClient jdbc;
    private final PaymentModes modes;
    private final DirectPayments direct;

    public PaymentSettings(JdbcClient jdbc, PaymentModes modes, DirectPayments direct) {
        this.jdbc = jdbc;
        this.modes = modes;
        this.direct = direct;
    }

    @Transactional(readOnly = true)
    public View view(UUID partner, boolean canEdit) {
        var enabled = direct.enabledMethods(partner);
        var stored = jdbc.sql("SELECT kind, enabled, instructions FROM partner_payment_method WHERE partner_id = :p").param("p", partner)
                .query((rs, n) -> new MethodSetting(rs.getString(1), rs.getBoolean(2), rs.getString(3))).list();
        var methods = KINDS.stream().map(kind -> stored.stream().filter(m -> m.kind().equals(kind)).findFirst()
                .orElseGet(() -> new MethodSetting(kind, enabled.stream().anyMatch(m -> m.kind().equals(kind)), null))).toList();
        var collectors = jdbc.sql("""
                        SELECT s.id, s.name, s.subject IS NOT NULL AS linked, c.specialist_id IS NOT NULL AS can_confirm
                        FROM specialist s LEFT JOIN payment_collector c ON c.specialist_id = s.id AND c.partner_id = s.partner_id
                        WHERE s.partner_id = :p AND s.active ORDER BY s.name, s.id
                        """)
                .param("p", partner)
                .query((rs, n) -> new Collector(rs.getObject(1, UUID.class), rs.getString(2), rs.getBoolean(3), rs.getBoolean(4))).list();
        // Direct payments never carry a commission, whatever rules or rates are configured.
        return new View(modes.mode(), 0, canEdit, methods, collectors);
    }

    @Transactional
    public View update(UUID partner, String actor, List<MethodSetting> methods) {
        if (methods.stream().map(MethodSetting::kind).distinct().count() != methods.size()
                || methods.stream().anyMatch(m -> !KINDS.contains(m.kind()))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown or repeated payment method");
        }
        jdbc.sql("SELECT id FROM partner WHERE id = :p FOR UPDATE").param("p", partner).query(UUID.class).single();
        var current = view(partner, true).methods();
        var merged = current.stream().map(old -> methods.stream().filter(m -> m.kind().equals(old.kind())).findFirst().orElse(old)).toList();
        if (merged.stream().noneMatch(MethodSetting::enabled)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Keep at least one payment method");
        }
        for (MethodSetting m : merged) {
            String instructions = m.instructions() == null || m.instructions().isBlank() ? null : m.instructions().strip();
            jdbc.sql("""
                            INSERT INTO partner_payment_method(partner_id, kind, enabled, instructions, updated_by)
                            VALUES (:p, :k, :e, :i, :a)
                            ON CONFLICT (partner_id, kind) DO UPDATE SET enabled = excluded.enabled,
                                instructions = excluded.instructions, updated_by = excluded.updated_by, updated_at = current_timestamp
                            """)
                    .param("p", partner).param("k", m.kind()).param("e", m.enabled()).param("i", instructions).param("a", actor).update();
        }
        audit(partner, actor, "methods_changed",
                merged.stream().filter(MethodSetting::enabled).map(MethodSetting::kind).collect(Collectors.joining(",")));
        return view(partner, true);
    }

    @Transactional
    public View collector(UUID partner, String actor, UUID specialist, boolean canConfirm) {
        jdbc.sql("SELECT id FROM specialist WHERE id = :s AND partner_id = :p AND active FOR UPDATE").param("s", specialist).param("p", partner)
                .query(UUID.class).optional().orElseThrow(() -> notFound("specialist_not_found", "Specialist not found"));
        int changed = canConfirm
                ? jdbc.sql("INSERT INTO payment_collector(specialist_id, partner_id, granted_by) VALUES (:s, :p, :a) ON CONFLICT DO NOTHING")
                        .param("s", specialist).param("p", partner).param("a", actor).update()
                : jdbc.sql("DELETE FROM payment_collector WHERE specialist_id = :s AND partner_id = :p")
                        .param("s", specialist).param("p", partner).update();
        if (changed > 0) audit(partner, actor, canConfirm ? "collector_granted" : "collector_revoked", specialist.toString());
        return view(partner, true);
    }

    private void audit(UUID partner, String actor, String action, String target) {
        jdbc.sql("""
                        INSERT INTO payment_settings_audit(partner_id, actor, action, detail)
                        VALUES (:p, :a, :ac, jsonb_build_object('target', CAST(:t AS text)))
                        """)
                .param("p", partner).param("a", actor).param("ac", action).param("t", target).update();
    }
}
