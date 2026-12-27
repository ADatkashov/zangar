package com.zangar.homeservices.specialists.application;

import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.env.Environment;

/**
 * B13 invite-delivery seam: tells the invited master (by phone) that a company expects them in
 * ZANGAR Pro. The master then proves the number through the existing Keycloak phone OTP — no
 * invite code exists, so nothing secret travels in the message itself. The production
 * implementation sends through the platform SMS provider (numbers stay inside Identity/the
 * provider) and registers behind this interface; until then only the DEV/TEST mock exists.
 * Logs carry ids only, never phone numbers.
 */
public interface InviteNotifier {
    /** Honesty label persisted on the invite row: "mock" means no message was actually sent. */
    String mode();

    void invited(UUID specialistId, UUID partnerId);
}

class MockInviteNotifier implements InviteNotifier {
    private static final Logger log = LoggerFactory.getLogger(MockInviteNotifier.class);

    @Override public String mode() { return "mock"; }

    @Override public void invited(UUID specialistId, UUID partnerId) {
        log.info("invite recorded for specialist {} of partner {} (mock delivery, no SMS sent)", specialistId, partnerId);
    }
}

@Configuration
class InviteNotifierConfig {
    @Bean
    InviteNotifier inviteNotifier(Environment env, @Value("${zangar.invites.provider:mock}") String provider) {
        if (!"mock".equals(provider)) {
            throw new IllegalStateException("Unknown invite provider '" + provider + "' (only 'mock' exists)");
        }
        if (env.matchesProfiles("prod")) {
            throw new IllegalStateException("Mock invite delivery must never run in prod");
        }
        return new MockInviteNotifier();
    }
}
