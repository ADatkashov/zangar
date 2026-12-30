package com.zangar.homeservices.profile.infrastructure;

import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Avatar reservations and uploads of one user. */
@Repository
public class AvatarRepository {
    public record Avatar(UUID id, String contentType, int sizeBytes, String storageKey, String status) {}

    private final JdbcClient jdbc;

    AvatarRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Serialises the avatar changes of one user until the transaction ends. */
    public void lock(String subject) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtextextended(:k, 0))").param("k", "avatar:" + subject).query(Object.class).optional();
    }

    /** @param status null for every status */
    public List<Avatar> rows(String subject, String status) {
        return jdbc.sql("SELECT id, content_type, size_bytes, storage_key, status FROM user_avatar WHERE subject = :s"
                        + (status == null ? "" : " AND status = :st"))
                .param("s", subject).param("st", status)
                .query((rs, n) -> new Avatar(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3), rs.getString(4), rs.getString(5))).list();
    }

    public void insert(UUID id, String subject, String contentType, int sizeBytes, String key) {
        jdbc.sql("INSERT INTO user_avatar(id, subject, content_type, size_bytes, storage_key) VALUES (:id, :s, :c, :n, :k)")
                .param("id", id).param("s", subject).param("c", contentType).param("n", sizeBytes).param("k", key).update();
    }

    public void markUploaded(UUID id, String key) {
        jdbc.sql("UPDATE user_avatar SET storage_key = :key, status = 'uploaded' WHERE id = :id").param("id", id).param("key", key).update();
    }

    public void delete(UUID id) {
        jdbc.sql("DELETE FROM user_avatar WHERE id = :id").param("id", id).update();
    }
}
