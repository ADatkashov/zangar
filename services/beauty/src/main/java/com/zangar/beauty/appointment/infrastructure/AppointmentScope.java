package com.zangar.beauty.appointment.infrastructure;

import java.util.Map;
import java.util.UUID;

/** The same audience predicate must constrain both the lookup and any subsequent update. */
public final class AppointmentScope {
    private final String where;
    private final Map<String, Object> params;

    private AppointmentScope(String where, Map<String, Object> params) {
        this.where = where;
        this.params = params;
    }

    public static AppointmentScope consumer(String consumer, UUID id) {
        return new AppointmentScope("a.id = :id AND a.consumer_subject = :consumer", Map.of("id", id, "consumer", consumer));
    }

    public static AppointmentScope partner(UUID partnerId, UUID id) {
        return new AppointmentScope("a.id = :id AND a.partner_id = :partner", Map.of("id", id, "partner", partnerId));
    }

    public static AppointmentScope pro(UUID specialistId, UUID id) {
        return new AppointmentScope("a.id = :id AND a.specialist_id = :specialist", Map.of("id", id, "specialist", specialistId));
    }

    public String where() { return where; }
    public Map<String, Object> params() { return params; }
}
