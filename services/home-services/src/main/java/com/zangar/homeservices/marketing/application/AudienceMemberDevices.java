package com.zangar.homeservices.marketing.application;

import org.springframework.stereotype.Service;
import com.zangar.homeservices.marketing.domain.Audience;
import com.zangar.homeservices.marketing.infrastructure.AudienceMemberRepository;
import com.zangar.homeservices.notifications.domain.AudienceDevices;

/** A consenting member of another direction needs a device here, or marketing push has nowhere to go. */
@Service
class AudienceMemberDevices implements AudienceDevices {
    private final AudienceMemberRepository members;

    AudienceMemberDevices(AudienceMemberRepository members) {
        this.members = members;
    }

    @Override
    public boolean mayRegister(String subject, String app) {
        return Audience.of(app == null ? "" : app.toUpperCase(java.util.Locale.ROOT))
                .filter(a -> a != Audience.CLIENT)
                .map(a -> members.consentedMember(a, subject))
                .orElse(false);
    }
}
