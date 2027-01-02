package com.zangar.beauty.shared;

import java.lang.annotation.Documented;
import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;

/**
 * How an endpoint finds its shard. Every controller method must have one (on itself or its class): without it the
 * endpoint gets no database connection once a second shard exists.
 */
@Documented
@Retention(RetentionPolicy.RUNTIME)
@Target({ElementType.TYPE, ElementType.METHOD})
public @interface Routed {
    enum By {
        /** Global or reference data only. */
        PRIMARY(null),
        /** The {@code city} request parameter. */
        CITY(null),
        /** The salon of the signed-in partner member. */
        MEMBER("SELECT city_id FROM partner_member WHERE subject = ?"),
        /** The signed-in specialist. */
        SPECIALIST("SELECT city_id FROM specialist WHERE subject = ?"),
        APPOINTMENT("SELECT city_id FROM appointment_request WHERE id = ?"),
        SERVICE("SELECT city_id FROM service_offer WHERE id = ?"),
        SALON("SELECT city_id FROM partner WHERE id = ?"),
        EMPLOYEE("SELECT city_id FROM specialist WHERE id = ?"),
        REVIEW("SELECT city_id FROM review WHERE id = ?"),
        /** The handler itself: several shards, or an identifier in the body. */
        IN_HANDLER(null);

        private final String cityQuery;

        By(String cityQuery) {
            this.cityQuery = cityQuery;
        }

        public String cityQuery() {
            return cityQuery;
        }
    }

    By value();

    /** The path variable holding the identifier. */
    String id() default "id";
}
