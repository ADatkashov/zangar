package com.zangar.homeservices.shared;

import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/**
 * Photos uploaded before they are attached have no city yet and sit where they were uploaded. Before a request
 * attaches them on another shard, their rows move there; the stored image does not. A row lives on one shard at a
 * time, so it is still found by its id when the request fails afterwards.
 */
@Component
class ShardPhotos {
    /** The column that is empty until the photo is attached. Only these tables can be named in a rule. */
    private static final Map<String, String> ATTACHMENT = Map.of("order_photo", "booking_id",
            "review_photo", "review_id");

    private final Shards shards;

    ShardPhotos(Shards shards) {
        this.shards = shards;
    }

    void bring(String table, String owner, Collection<?> ids, String target) {
        String column = ATTACHMENT.get(table);
        List<UUID> wanted = ids.stream().filter(UUID.class::isInstance).map(UUID.class::cast).distinct().toList();
        if (column == null) {
            throw new IllegalStateException("not a photo table: " + table);
        }
        if (wanted.isEmpty()) {
            return;
        }
        String unattached = " FROM " + table + " WHERE owner_subject = :o AND id IN (:ids) AND " + column + " IS NULL";
        for (String code : shards.codes()) {
            if (code.equals(target)) {
                continue;
            }
            JdbcClient source = JdbcClient.create(shards.router().sideDataSource(code));
            List<String> rows = source.sql("SELECT to_jsonb(" + table + ")::text" + unattached)
                    .param("o", owner).param("ids", wanted).query(String.class).list();
            if (!rows.isEmpty()) {
                // Written first and removed second: a failure in between leaves a copy, never a loss.
                JdbcClient.create(shards.router().sideDataSource(target))
                        .sql("INSERT INTO " + table + " SELECT * FROM jsonb_populate_recordset(NULL::" + table
                                + ", CAST(:rows AS jsonb)) ON CONFLICT (id) DO NOTHING")
                        .param("rows", "[" + String.join(",", rows) + "]").update();
                source.sql("DELETE" + unattached).param("o", owner).param("ids", wanted).update();
            }
        }
    }
}
