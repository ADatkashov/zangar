package com.zangar.beauty.appointment.domain;

import com.zangar.beauty.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;

/** A consumer's request: one visit with one or more services of one salon, in the chosen order. */
public record CreateAppointment(List<UUID> serviceIds, UUID specialistId, OffsetDateTime slotStart) {
    public static final int MAX_SERVICES = 10;

    public static CreateAppointment of(UUID serviceId, List<UUID> serviceIds, UUID specialistId, OffsetDateTime slotStart) {
        if ((serviceId == null) == (serviceIds == null || serviceIds.isEmpty())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Send either serviceId or serviceIds");
        }
        return new CreateAppointment(checkedServices(serviceId == null ? serviceIds : List.of(serviceId)), specialistId, slotStart);
    }

    public static List<UUID> checkedServices(List<UUID> ids) {
        if (ids.isEmpty() || ids.size() > MAX_SERVICES || ids.stream().anyMatch(id -> id == null)
                || ids.stream().distinct().count() != ids.size()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid service list");
        }
        return List.copyOf(ids);
    }

    /** Stored with the appointment so that a later assignment or reschedule does not change what a replay means. */
    public String fingerprint() {
        return serviceIds.stream().map(UUID::toString).collect(Collectors.joining(","))
                + "|" + (specialistId == null ? "" : specialistId) + "|" + slotStart.toInstant();
    }
}
