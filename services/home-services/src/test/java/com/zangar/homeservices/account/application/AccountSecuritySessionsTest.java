package com.zangar.homeservices.account.application;

import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.web.ApiException;
import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;

class AccountSecuritySessionsTest {
    @Test void signingOutOtherSessionsContinuesPastOneThatAlreadyEnded() {
        var identities = mock(IdentityAdminClient.class);
        var sessions = List.of(session("current"), session("gone"), session("live"));
        when(identities.sessions(anyString())).thenReturn(sessions);
        doThrow(new ApiException(HttpStatus.NOT_FOUND, "session_not_found", "Session not found"))
                .when(identities).deleteSession("me", "gone");

        new AccountSecurityService(identities, mock(SecurityEvents.class)).deleteOtherSessions("me", "current");

        verify(identities).deleteSession("me", "live");
    }

    private static IdentityAdminClient.Session session(String id) {
        return new IdentityAdminClient.Session(id, null, Instant.EPOCH, Instant.EPOCH, List.of());
    }
}
