package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.infrastructure.AppointmentWriteRepository;
import org.springframework.stereotype.Service;

import java.util.UUID;

/** Lets another module add to a visit's history, which feeds notifications and realtime signals. */
@Service
public class VisitHistory {
    private final AppointmentWriteRepository writes;

    VisitHistory(AppointmentWriteRepository writes) {
        this.writes = writes;
    }

    /** Something happened to the visit that left its status as it was. */
    public void note(UUID appointmentId, String actorRole, String actorSubject, String action, String status) {
        writes.addEvent(appointmentId, actorRole, actorSubject, action, status, status, null);
    }
}
