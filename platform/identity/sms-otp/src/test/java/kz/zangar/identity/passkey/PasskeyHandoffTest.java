package kz.zangar.identity.passkey;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.HashMap;
import java.util.Map;
import kz.zangar.identity.otp.AtomicStore;
import org.junit.jupiter.api.Test;

class PasskeyHandoffTest {
    private static final class Store implements AtomicStore {
        final Map<String, Map<String, String>> values = new HashMap<>();
        long ttl;

        @Override public void put(String key, long ttlSeconds, Map<String, String> value) { values.put(key, value); ttl = ttlSeconds; }
        @Override public Map<String, String> take(String key) { return values.remove(key); }
        @Override public boolean putIfAbsent(String key, long ttlSeconds) { return values.putIfAbsent(key, Map.of()) == null; }
        @Override public boolean contains(String key) { return values.containsKey(key); }
        @Override public Map<String, String> get(String key) { return values.get(key); }
    }

    private final Store store = new Store();
    private final PasskeyHandoff handoff = new PasskeyHandoff(store);
    private final PasskeyHandoff.Ticket ticket = new PasskeyHandoff.Ticket("user", "zangar-client", "c".repeat(43), "session");

    @Test void ticketIsUsedOnceAndCarriesItsBinding() {
        String value = handoff.create(ticket);
        assertEquals(PasskeyHandoff.TTL_SECONDS, store.ttl);
        assertEquals(ticket, handoff.consume(value));
        assertNull(handoff.consume(value), "a replayed ticket must not work");
    }

    @Test void onlyTheHashIsStoredAndTicketsDiffer() {
        String first = handoff.create(ticket);
        assertNotEquals(first, handoff.create(ticket));
        assertFalse(store.values.keySet().stream().anyMatch(k -> k.contains(first)));
    }

    @Test void malformedOrUnknownTicketsAreRefused() {
        assertNull(handoff.consume(null));
        assertNull(handoff.consume("short"));
        assertNull(handoff.consume("x".repeat(43)));
    }

    @Test void onlyARecentSignInIsFresh() {
        assertTrue(PasskeyHandoff.fresh(1_000, 1_000 + PasskeyHandoff.MAX_AUTH_AGE_SECONDS));
        assertFalse(PasskeyHandoff.fresh(1_000, 1_001 + PasskeyHandoff.MAX_AUTH_AGE_SECONDS));
        assertFalse(PasskeyHandoff.fresh(0, 10));
    }
}
