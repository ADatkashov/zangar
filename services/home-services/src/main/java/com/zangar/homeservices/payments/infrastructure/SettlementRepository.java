package com.zangar.homeservices.payments.infrastructure;

import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** Writes of the settlement ledger and of provider receipts. */
@Repository
public class SettlementRepository {
    private final JdbcClient jdbc;

    public SettlementRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public UUID partnerOf(UUID orderId) {
        return jdbc.sql("SELECT partner_id FROM booking_request WHERE id = :id")
                .param("id", orderId).query(UUID.class).optional()
                .orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
    }

    public void addLeg(UUID intentId, UUID partnerId, String kind, int amountTenge, String provider) {
        jdbc.sql("INSERT INTO payment_settlement(id, intent_id, partner_id, kind, amount_tenge, provider) VALUES (:id, :intent, :partner, :kind, :amount, :provider)")
                .param("id", UUID.randomUUID()).param("intent", intentId).param("partner", partnerId)
                .param("kind", kind).param("amount", amountTenge).param("provider", provider).update();
    }

    public boolean settled(UUID intentId) {
        return jdbc.sql("SELECT 1 FROM payment_settlement WHERE intent_id = :i AND kind = 'partner_payable'")
                .param("i", intentId).query(Integer.class).optional().isPresent();
    }

    /** Empty for a new operation reference; otherwise whether it repeats the same intent and amount. */
    public Optional<Boolean> repeatsReceipt(UUID intentId, int amount, String provider, String kind, String reference) {
        return jdbc.sql("""
                SELECT intent_id=:id AND amount_tenge=:amount FROM payment_receipt
                WHERE provider=:provider AND kind=:kind AND operation_ref=:ref
                """).param("id",intentId).param("amount",amount).param("provider",provider)
                .param("kind",kind).param("ref",reference).query(Boolean.class).optional();
    }

    public Optional<Integer> capturedPayable(UUID intentId) {
        return jdbc.sql("""
                SELECT amount_tenge FROM payment_settlement WHERE intent_id=:id AND kind='partner_payable'
                """).param("id",intentId).query(Integer.class).optional();
    }

    public long transferred(UUID intentId) {
        return jdbc.sql("""
                    SELECT coalesce(sum(amount_tenge),0) FROM payment_receipt WHERE intent_id=:id AND kind='transfer'
                    """).param("id",intentId).query(Long.class).single();
    }

    public int addReceipt(String provider, String reference, UUID intentId, String kind, int amount) {
        return jdbc.sql("""
                INSERT INTO payment_receipt(provider,operation_ref,intent_id,kind,amount_tenge)
                VALUES (:provider,:ref,:id,:kind,:amount) ON CONFLICT DO NOTHING
                """).param("provider",provider).param("ref",reference).param("id",intentId)
                .param("kind",kind).param("amount",amount).update();
    }
}
