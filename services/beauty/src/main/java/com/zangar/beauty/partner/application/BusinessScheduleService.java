package com.zangar.beauty.partner.application;

import com.zangar.beauty.partner.domain.ScheduleDay;
import com.zangar.beauty.partner.domain.SchedulePolicy;
import com.zangar.beauty.partner.infrastructure.ScheduleRepository;
import com.zangar.beauty.security.TenantAccess;
import java.util.List;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Weekly working hours of the salon. */
@Service
public class BusinessScheduleService {
    private final ScheduleRepository schedules;
    private final TenantAccess tenants;

    public BusinessScheduleService(ScheduleRepository schedules, TenantAccess tenants) {
        this.schedules = schedules;
        this.tenants = tenants;
    }

    @Transactional(readOnly = true)
    public List<ScheduleDay> schedule(Jwt jwt) {
        return schedules.list(tenants.partnerOf(jwt).id());
    }

    @Transactional
    public void replace(Jwt jwt, ScheduleWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        SchedulePolicy.requireValid(body.days());
        schedules.replace(partner.id(), body.days());
    }
}
