package com.zangar.homeservices.support.infrastructure;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Thread photos of support requests. */
@Repository
public class SupportPhotoRepository {
    private final JdbcClient jdbc;

    SupportPhotoRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Unattached reservations older than {@code before}; uploaded ones too while the request does not exist. */
    public List<SupportPhotoRow> stale(String owner, UUID supportId, boolean pending, java.sql.Timestamp before) {
        return jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo WHERE owner_subject = :o AND support_request_id = :s AND support_message_id IS NULL "
                        + (pending ? "" : "AND status = 'requested' ") + "AND created_at < :before")
                .param("o", owner).param("s", supportId).param("before", before)
                .query((rs, n) -> SupportPhotoRow.read(rs)).list();
    }

    public int deleteUnattached(UUID photoId, String owner) {
        return jdbc.sql("DELETE FROM thread_photo WHERE id = :id AND owner_subject = :o AND support_message_id IS NULL")
                .param("id", photoId).param("o", owner).update();
    }

    public long countUnattached(String owner, UUID supportId) {
        return jdbc.sql("SELECT count(*) FROM thread_photo WHERE owner_subject = :o AND support_request_id = :s AND support_message_id IS NULL")
                .param("o", owner).param("s", supportId).query(Long.class).single();
    }

    public long countUnattachedSupport(String owner) {
        return jdbc.sql("SELECT count(*) FROM thread_photo WHERE owner_subject = :o AND support_message_id IS NULL AND dispute_message_id IS NULL")
                .param("o", owner).query(Long.class).single();
    }

    public void insert(UUID id, String owner, UUID supportId, String contentType, int sizeBytes, String key) {
        jdbc.sql("INSERT INTO thread_photo(id, owner_subject, support_request_id, content_type, size_bytes, storage_key) VALUES (:id, :o, :s, :c, :z, :k)")
                .param("id", id).param("o", owner).param("s", supportId).param("c", contentType).param("z", sizeBytes).param("k", key).update();
    }

    public Optional<SupportPhotoRow> photo(UUID id) {
        return jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo WHERE id = :id")
                .param("id", id).query((rs, n) -> SupportPhotoRow.read(rs)).optional();
    }

    public Optional<SupportPhotoRow> owned(UUID photoId, String owner, UUID supportId) {
        return jdbc.sql("SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo WHERE id = :id AND owner_subject = :o AND support_request_id = :s")
                .param("id", photoId).param("o", owner).param("s", supportId).query((rs, n) -> SupportPhotoRow.read(rs)).optional();
    }

    public void markUploaded(UUID photoId, String key) {
        jdbc.sql("UPDATE thread_photo SET storage_key = :key, status = 'uploaded', uploaded_at = current_timestamp WHERE id = :id AND status = 'requested'")
                .param("id", photoId).param("key", key).update();
    }

    public Optional<String> uploadedKey(UUID photoId, UUID supportId) {
        return jdbc.sql("SELECT storage_key FROM thread_photo WHERE id = :id AND support_request_id = :s AND status = 'uploaded'")
                .param("id", photoId).param("s", supportId).query(String.class).optional();
    }
}
