package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.AppointmentLifecycle;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.ControlAppointmentDetail;
import com.zangar.beauty.appointment.domain.ControlAppointmentFilter;
import com.zangar.beauty.appointment.infrastructure.AppointmentReadRepository;
import com.zangar.beauty.appointment.infrastructure.ControlAppointmentRepository;
import com.zangar.beauty.web.PageQuery;
import com.zangar.beauty.web.PageResult;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Platform-wide read-only appointment registry. */
@Service
public class ControlAppointmentService {
    private final AppointmentReadRepository reads;
    private final ControlAppointmentRepository registry;

    ControlAppointmentService(AppointmentReadRepository reads, ControlAppointmentRepository registry) {
        this.reads = reads;
        this.registry = registry;
    }

    @Transactional(readOnly = true)
    public PageResult<AppointmentView> appointments(ControlAppointmentFilter filter, PageQuery page) {
        ControlAppointmentFilter checked = filter.withStatus(AppointmentLifecycle.checkedStatus(filter.status()));
        return page.result(registry.count(checked), registry.page(checked, page.size(), page.offset()));
    }

    @Transactional(readOnly = true)
    public ControlAppointmentDetail appointment(UUID id) {
        return new ControlAppointmentDetail(reads.controlAppointment(id), registry.history(id));
    }
}
