package com.zangar.homeservices.home.infrastructure;

import com.zangar.homeservices.home.application.HomeRows.CardRow;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.UUID;

/** The one definition of a service card a customer may see and book. {@code l} is a validated language. */
final class HomeSql {
    private HomeSql() {}

    /** Conditions of a bookable service of city {@code :c}; needs {@code service_offer o} and {@code service_category c}. */
    static final String VISIBLE = " o.active AND o.moderation_state = 'approved' AND o.city = :c"
            + " AND (o.category_id IS NULL OR (c.active AND (c.cities IS NULL OR :c = ANY(c.cities))))";

    static final String FROM = " FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id ";

    static final String IMAGE = "coalesce((SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o.id AND g.available"
            + " ORDER BY g.sort_order, g.id LIMIT 1), o.image_key)";

    static String title(String l) {
        return l.equals("ru") ? "o.title" : "coalesce(o.title_" + l + ", o.title)";
    }

    static String columns(String l) {
        return "o.id, " + title(l) + " AS title, offer_price(o.id, o.price_type, o.price_from) AS price, o.price_from AS base_price,"
                + " o.price_type, o.currency, " + IMAGE + " AS image_key";
    }

    static CardRow card(ResultSet rs, int i) throws SQLException {
        return new CardRow(rs.getObject("id", UUID.class), rs.getString("title"), rs.getInt("price"), rs.getInt("base_price"),
                rs.getString("price_type"), rs.getString("currency").trim(), rs.getString("image_key"));
    }
}
