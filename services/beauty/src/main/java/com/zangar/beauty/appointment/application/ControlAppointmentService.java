package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.AppointmentLifecycle;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.infrastructure.AppointmentReadRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Platform-wide read-only appointment registry. */
@Service
public class ControlAppointmentService {
    private final AppointmentReadRepository reads;

    ControlAppointmentService(AppointmentReadRepository reads) {
        this.reads = reads;
    }

    @Transactional(readOnly = true)
    public List<AppointmentView> appointments(UUID partnerId, String status) {
        return reads.controlAppointments(partnerId, AppointmentLifecycle.checkedStatus(status));
    }

    @Transactional(readOnly = true)
    public AppointmentView appointment(UUID id) {
        return reads.controlAppointment(id);
    }
}
