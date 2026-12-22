package com.zangar.homeservices.booking;

import static com.zangar.homeservices.booking.BookingRepository.iso;

import com.zangar.homeservices.booking.Dtos.*;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
class WorkPhotoRepository {
    private final JdbcClient jdbc;

    WorkPhotoRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    int photoCount(UUID booking) {
        return jdbc.sql("SELECT count(*) FROM booking_photo WHERE booking_id = :b AND (status = 'uploaded' OR created_at > current_timestamp - interval '24 hours')").param("b", booking).query(Integer.class).single();
    }

    void insertPhoto(UUID id, UUID booking, String kind, String contentType, int size, String key, UUID specialist) {
        jdbc.sql("""
                INSERT INTO booking_photo(id, booking_id, kind, content_type, size_bytes, storage_key, uploaded_by)
                VALUES (:id, :b, :k, :c, :s, :key, :sp)""")
                .param("id", id).param("b", booking).param("k", kind).param("c", contentType).param("s", size).param("key", key)
                .param("sp", specialist).update();
    }

    private static final String PHOTO_SELECT = "SELECT id, booking_id, kind, content_type, size_bytes, status, created_at FROM booking_photo ";

    private static PhotoView photoRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new PhotoView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getInt(5),
                rs.getString(6), iso(rs.getObject(7, OffsetDateTime.class)));
    }

    List<PhotoView> photos(UUID booking, boolean uploadedOnly) {
        return jdbc.sql(PHOTO_SELECT + "WHERE booking_id = :b" + (uploadedOnly ? " AND status = 'uploaded'" : " AND (status = 'uploaded' OR created_at > current_timestamp - interval '24 hours')") + " ORDER BY created_at, id")
                .param("b", booking).query(WorkPhotoRepository::photoRow).list();
    }

    /** The photo and its storage key, only if it belongs to this booking and was requested by this specialist. */
    Optional<String[]> photoKey(UUID booking, UUID photo, UUID specialist) {
        return jdbc.sql("SELECT storage_key, size_bytes, content_type FROM booking_photo WHERE id = :p AND booking_id = :b AND uploaded_by = :s")
                .param("p", photo).param("b", booking).param("s", specialist)
                .query((rs, n) -> new String[]{rs.getString(1), Integer.toString(rs.getInt(2)), rs.getString(3)}).optional();
    }

    /** Storage key of an UPLOADED photo of this booking (ownership of the booking is checked by the caller). */
    Optional<String> uploadedPhotoKey(UUID booking, UUID photo) {
        return jdbc.sql("SELECT storage_key FROM booking_photo WHERE id = :p AND booking_id = :b AND status = 'uploaded'")
                .param("p", photo).param("b", booking).query(String.class).optional();
    }

    /** A reservation that was never confirmed within 24 hours is expired: it no longer counts and cannot be confirmed. */
    boolean photoReservationExpired(UUID photo) {
        return jdbc.sql("SELECT count(*) FROM booking_photo WHERE id = :p AND status = 'requested' AND created_at <= current_timestamp - interval '24 hours'")
                .param("p", photo).query(Integer.class).single() == 1;
    }

    boolean markUploaded(UUID photo) {
        return jdbc.sql("UPDATE booking_photo SET status = 'uploaded', uploaded_at = current_timestamp WHERE id = :p AND status = 'requested'")
                .param("p", photo).update() == 1;
    }

    /** Removes the specialist's own photo row; returns its storage key, or empty when there was nothing to remove (already deleted or not theirs). */
    Optional<String[]> deletePhoto(UUID booking, UUID photo, UUID specialist) {
        return jdbc.sql("DELETE FROM booking_photo WHERE id = :p AND booking_id = :b AND uploaded_by = :s RETURNING storage_key, kind")
                .param("p", photo).param("b", booking).param("s", specialist)
                .query((rs, n) -> new String[]{rs.getString(1), rs.getString(2)}).optional();
    }

    PhotoView photo(UUID id) {
        return jdbc.sql(PHOTO_SELECT + "WHERE id = :id").param("id", id).query(WorkPhotoRepository::photoRow).single();
    }
}
