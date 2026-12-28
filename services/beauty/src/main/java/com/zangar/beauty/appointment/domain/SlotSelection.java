package com.zangar.beauty.appointment.domain;

import com.zangar.beauty.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;

/** Services of a slot request: the one in the URL, or the whole selection that includes it. */
public final class SlotSelection {
    private SlotSelection() {}

    public static List<UUID> of(UUID pathService, List<UUID> selection) {
        if (selection == null || selection.isEmpty()) return List.of(pathService);
        if (!selection.contains(pathService)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "serviceIds must include the service of the URL");
        }
        return CreateAppointment.checkedServices(selection);
    }
}
