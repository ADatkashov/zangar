package com.zangar.homeservices.support.infrastructure;

import java.time.OffsetDateTime;
import java.util.UUID;

public record SupportPhotoRow(UUID id, String owner, String contentType, int sizeBytes, String storageKey, String status, String createdAt) {
    static SupportPhotoRow read(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new SupportPhotoRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getInt(4), rs.getString(5), rs.getString(6),
                rs.getObject(7, OffsetDateTime.class).toString());
    }
}
