package com.zangar.homeservices.shared;

import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;

/** Finds the shard of the thing a request is about. Nothing found means the primary, which answers "not found". */
@Component
public class ShardEntities {
    /** City rows: the shard that serves their city is the one that shows them. */
    private static final Map<String, String> CITY_ROWS = Map.ofEntries(
            row("booking", "booking_request"), row("offer", "service_offer"), row("specialist", "specialist"),
            row("dispute", "dispute"), row("intent", "payment_intent"), row("return", "payment_return"),
            row("review", "review"), row("zone", "geo_zone"), row("district", "geo_district"),
            row("orderphoto", "booking_photo"), row("reviewphoto", "review_photo"),
            row("homeoffer", "home_special_offer"), row("connection", "specialist_connection_request"),
            row("complaint", "review_complaint"), row("restriction", "account_restriction"));

    private final Shards shards;

    ShardEntities(Shards shards) {
        this.shards = shards;
    }

    private static Map.Entry<String, String> row(String entity, String table) {
        return Map.entry(entity, "SELECT 1 FROM " + table + " WHERE id = ?");
    }

    static boolean known(String entity) {
        return CITY_ROWS.containsKey(entity) || "partner".equals(entity);
    }

    public Optional<String> shardOf(String entity, UUID id) {
        if ("partner".equals(entity)) {
            return shards.primaryValue("SELECT city FROM partner WHERE id = ?", id).map(shards::shardOfCity);
        }
        String query = CITY_ROWS.get(entity);
        if (query == null) {
            throw new IllegalStateException("unknown routed entity: " + entity);
        }
        return shards.find(query, id);
    }

    /** A company's data is on the shard of its profile city (V102 keeps a company on one shard). */
    public String companyShard() {
        return shards.primaryValue("SELECT p.city FROM partner_member m JOIN partner p ON p.id = m.partner_id "
                + "WHERE m.subject = ?", subject()).map(shards::shardOfCity).orElse(shards.primary());
    }

    public String specialistShard() {
        return shards.find("SELECT 1 FROM specialist WHERE subject = ?", subject()).orElseGet(this::companyShard);
    }

    private static String subject() {
        var authentication = SecurityContextHolder.getContext().getAuthentication();
        return authentication == null ? "" : authentication.getName();
    }
}
