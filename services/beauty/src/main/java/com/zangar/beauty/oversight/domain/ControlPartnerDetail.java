package com.zangar.beauty.oversight.domain;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;

/** memberCount only: accounts are not exposed. */
public record ControlPartnerDetail(
        ControlPartner partner, int memberCount, List<ControlWorkingDay> schedule, List<ControlSpecialist> specialists,
        List<ControlService> services, Map<String, Long> appointmentsByStatus, BigDecimal ratingAverage, int ratingCount) {}
