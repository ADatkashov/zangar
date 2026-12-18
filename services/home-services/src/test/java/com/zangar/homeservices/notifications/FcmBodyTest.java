package com.zangar.homeservices.notifications;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class FcmBodyTest {
    private static final String[] ACTIONS = {"create", "decision_due", "work_due", "confirm", "accept", "decline", "assign", "depart",
            "arrive", "start", "complete", "auto_decline", "cancel", "reschedule", "reschedule_requested", "estimate_proposed",
            "estimate_approved", "estimate_rejected", "completion_confirmed", "problem_reported", "review", "dispute_opened",
            "dispute_resolved", "dispute_rejected", "dispute_message", "support_message", "application_submitted"};

    @Test void everyDomainActionHasItsOwnTextInEveryLocale() {
        String generic = FcmProvider.localizedBody("en", "unknown_action", "client");
        for (String a : ACTIONS)
            for (String l : new String[]{"ru", "kk", "en"})
                assertNotEquals(FcmProvider.localizedBody(l, "unknown_action", "client"), FcmProvider.localizedBody(l, a, "client"), a + "/" + l);
        assertEquals("New notification", generic);
    }

    @Test void bodyNeverCarriesPersonalData() {
        for (String a : ACTIONS) assertFalse(FcmProvider.localizedBody("ru", a, "pro").matches(".*\\d{4,}.*"));
    }
}
