package com.zangar.beauty.appointment.application;

import com.zangar.beauty.appointment.domain.TimeOffView;
import com.zangar.beauty.appointment.infrastructure.TimeOffRepository;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.web.ApiException;
import com.zangar.beauty.web.Inputs;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Specialist time off entered by the salon; it removes the specialist from slot availability. */
@Service
public class SpecialistTimeOffService {
    private final TimeOffRepository timeOffs;
    private final TenantAccess tenants;
    private final SpecialistCommitments commitments;

    SpecialistTimeOffService(TimeOffRepository timeOffs, TenantAccess tenants, SpecialistCommitments commitments) {
        this.timeOffs = timeOffs;
        this.tenants = tenants;
        this.commitments = commitments;
    }

    @Transactional
    public TimeOffView createTimeOff(UUID partnerId, UUID specialistId, OffsetDateTime startsAt, OffsetDateTime endsAt, String reason) {
        if (!endsAt.toInstant().isAfter(startsAt.toInstant())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_time_off", "End must be after start");
        }
        requireSpecialist(partnerId, specialistId);
        commitments.requireFree(partnerId, specialistId, startsAt.toInstant(), endsAt.toInstant());
        UUID id = UUID.randomUUID();
        timeOffs.insert(id, specialistId, partnerId, startsAt, endsAt, Inputs.blankToNull(reason));
        return timeOffs.find(partnerId, specialistId, id).orElseThrow(SpecialistTimeOffService::timeOffNotFound);
    }

    @Transactional(readOnly = true)
    public List<TimeOffView> timeOffs(UUID partnerId, UUID specialistId) {
        requireSpecialist(partnerId, specialistId);
        return timeOffs.list(partnerId, specialistId);
    }

    @Transactional
    public void deleteTimeOff(UUID partnerId, UUID specialistId, UUID timeOffId) {
        if (timeOffs.delete(partnerId, specialistId, timeOffId) == 0) {
            throw timeOffNotFound();
        }
    }

    private void requireSpecialist(UUID partnerId, UUID specialistId) {
        if (!tenants.ownSpecialist(partnerId, specialistId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
    }

    private static ApiException timeOffNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "time_off_not_found", "Time off not found");
    }
}
