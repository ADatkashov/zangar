package com.zangar.beauty.appointment.domain;

import java.util.List;

public record ControlAppointmentDetail(AppointmentView appointment, List<AppointmentHistoryEntry> history) {}
