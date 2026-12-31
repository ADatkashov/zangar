package com.zangar.platformcore.companies.application;

import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.Json;
import com.zangar.globaldata.hub.InboundHandler;
import com.zangar.platformcore.channel.domain.StreamDefinition;
import com.zangar.platformcore.companies.domain.Profile;
import com.zangar.platformcore.companies.domain.ProfileData;
import com.zangar.platformcore.identity.application.SubjectHolder;
import com.zangar.platformcore.web.ControlAccess;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import tools.jackson.core.JacksonException;

/** Global Company Identity (ADR-025). Off unless switched on; an empty admin list lets nobody in. */
@Configuration
@ConditionalOnProperty(name = "zangar.core.companies.enabled", havingValue = "true")
public class CompanyModule {
    static final String PROFILE_CHANGED = "companies.profile.changed";

    @Bean
    StreamDefinition companiesStream() {
        return new StreamDefinition(CompanyState.STREAM, Set.copyOf(Profile.DOMAINS));
    }

    /** A member of a company profile holds a role in that domain: it keeps a deletion open and ends with it. */
    @Bean
    SubjectHolder companyMembership(CompanyProfiles profiles) {
        return new SubjectHolder() {
            @Override
            public Set<String> domainsHolding(String subject) {
                return profiles.domainsWithMember(subject);
            }

            @Override
            public void forget(String subject) {
                profiles.forgetSubject("identity-erasure", subject);
            }
        };
    }

    @Bean
    ControlAccess companyAccess(@Value("${zangar.core.companies.admins:}") String admins) {
        return new ControlAccess(admins);
    }

    /** A domain's profile as a whole: the sender can only speak for its own domain. */
    @Bean
    InboundHandler companyProfileChanged(CompanyProfiles profiles) {
        return new InboundHandler() {
            @Override
            public String type() {
                return PROFILE_CHANGED;
            }

            @Override
            public Ordering ordering() {
                return Ordering.STATE;
            }

            @Override
            public Set<String> sources() {
                return Set.copyOf(Profile.DOMAINS);
            }

            @Override
            public void handle(Envelope event) {
                apply(event, profiles);
            }
        };
    }

    private static void apply(Envelope event, CompanyProfiles profiles) {
        UUID profileId;
        ProfileData data = null;
        try {
            profileId = UUID.fromString(event.aggregateId());
            if (!event.deleted()) {
                data = Json.MAPPER.treeToValue(event.payload(), ProfileData.class);
            }
        } catch (IllegalArgumentException | JacksonException e) {
            throw invalid();
        }
        if (!profileId.toString().equals(event.aggregateId()) || data != null && !data.valid()) {
            throw invalid();
        }
        if (data == null) {
            profiles.erase(event.source(), profileId);
        } else if (!profiles.report(event.source(), profileId, data)) {
            throw new InboundHandler.Rejected("profile_erased", false);
        }
    }

    private static InboundHandler.Rejected invalid() {
        return new InboundHandler.Rejected("invalid_payload", false);
    }
}
