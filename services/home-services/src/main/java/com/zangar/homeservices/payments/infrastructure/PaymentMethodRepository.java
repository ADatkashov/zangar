package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.application.client.ClientPaymentViews.MethodView;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** A consumer's saved cards (online mode only). Every query is scoped to the consumer. */
@Repository
public class PaymentMethodRepository {
    public record SavedCard(UUID id, String brand, String last4) {}

    private final JdbcClient jdbc;

    public PaymentMethodRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static MethodView view(ResultSet rs, int n) throws SQLException {
        return new MethodView(rs.getObject("id", UUID.class), rs.getString("provider"), rs.getString("brand"),
                rs.getString("last4"), rs.getBoolean("is_default"));
    }

    private static SavedCard card(ResultSet rs, int n) throws SQLException {
        return new SavedCard(rs.getObject("id", UUID.class), rs.getString("brand"), rs.getString("last4"));
    }

    public long count(String consumer) {
        return jdbc.sql("SELECT count(*) FROM payment_method WHERE consumer_subject = :c")
                .param("c", consumer).query(Long.class).optional().orElse(0L);
    }

    public void addTestCard(String consumer, Object brand, Object last4, Object isDefault) {
        jdbc.sql("INSERT INTO payment_method(id, consumer_subject, provider, brand, last4, is_default) VALUES (:id, :c, 'mock', :brand, :last4, :def)")
                .param("id", UUID.randomUUID()).param("c", consumer).param("brand", brand).param("last4", last4).param("def", isDefault).update();
    }

    public void add(UUID id, String consumer, String provider, String brand, String last4, boolean isDefault) {
        jdbc.sql("INSERT INTO payment_method(id, consumer_subject, provider, brand, last4, is_default) VALUES (:id, :c, :p, :brand, :last4, :def)")
                .param("id", id).param("c", consumer).param("p", provider).param("brand", brand)
                .param("last4", last4).param("def", isDefault).update();
    }

    public Optional<SavedCard> find(String consumer, UUID id) {
        return jdbc.sql("SELECT id, brand, last4 FROM payment_method WHERE id = :id AND consumer_subject = :c")
                .param("id", id).param("c", consumer)
                .query(PaymentMethodRepository::card)
                .optional();
    }

    public Optional<SavedCard> preferred(String consumer) {
        return jdbc.sql("""
                        SELECT id, brand, last4 FROM payment_method WHERE consumer_subject = :c
                        ORDER BY is_default DESC, created_at LIMIT 1
                        """)
                .param("c", consumer)
                .query(PaymentMethodRepository::card)
                .optional();
    }

    public List<MethodView> list(String consumer) {
        return jdbc.sql("""
                        SELECT id, provider, brand, last4, is_default FROM payment_method
                        WHERE consumer_subject = :c ORDER BY is_default DESC, created_at
                        """)
                .param("c", consumer)
                .query(PaymentMethodRepository::view)
                .list();
    }

    public Optional<MethodView> byId(UUID id) {
        return jdbc.sql("SELECT id, provider, brand, last4, is_default FROM payment_method WHERE id = :id")
                .param("id", id)
                .query(PaymentMethodRepository::view)
                .optional();
    }

    public int delete(String consumer, UUID id) {
        return jdbc.sql("DELETE FROM payment_method WHERE id = :id AND consumer_subject = :c")
                .param("id", id).param("c", consumer).update();
    }
}
