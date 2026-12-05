package kz.zangar.identity.otp;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class NativeTransactionsTest {
    static final String PHONE = "+77011234567";
    static final String CHALLENGE = "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM";   // RFC 7636 example
    MutableClock clock;
    MemoryStore store;
    NativeTransactions tx;

    @BeforeEach void setUp() {
        clock = new MutableClock();
        store = new MemoryStore(clock);
        tx = new NativeTransactions(store, new OtpService.Hasher("0123456789abcdef0123456789abcdef".getBytes()));
    }

    private NativeTransactions.Txn sample() {
        return new NativeTransactions.Txn(PHONE, "zangar-client", "zangar://callback", CHALLENGE, "st", "no", "openid");
    }

    @Test void theHandleBindsEverythingChosenAtTheRequestStep() {
        String id = tx.create(sample(), 120);
        var t = tx.get(id);
        assertEquals(sample(), t, "verify must continue exactly the attempt that was requested");
    }

    @Test void reading_a_handle_does_not_consume_it_so_wrong_guesses_keep_the_attempt() {
        String id = tx.create(sample(), 120);
        assertNotNull(tx.get(id));
        assertNotNull(tx.get(id));
    }

    @Test void endingAHandleMakesItUnusable() {
        String id = tx.create(sample(), 120);
        tx.end(id);
        assertNull(tx.get(id));
    }

    @Test void theHandleExpiresWithTheCode() {
        String id = tx.create(sample(), 120);
        clock.advanceSeconds(121);
        assertNull(tx.get(id));
    }

    @Test void handlesAreRandomAndUnguessable() {
        String a = tx.create(sample(), 120), b = tx.create(sample(), 120);
        assertNotEquals(a, b);
        assertEquals(43, a.length());
        assertNull(tx.get(a.substring(0, 42) + (a.endsWith("A") ? "B" : "A")), "a near miss must not resolve");
    }

    @Test void malformedHandlesNeverReachTheStore() {
        for (String bad : new String[]{null, "", "short", "x".repeat(44), "!".repeat(43), "../".repeat(15)}) assertNull(tx.get(bad), String.valueOf(bad));
        assertDoesNotThrow(() -> tx.end(null));
        assertDoesNotThrow(() -> tx.end("short"));
    }

    @Test void theStoreHoldsNeitherTheHandleNorThePhoneInItsKeys() {
        String id = tx.create(sample(), 120);
        String dump = store.dump();
        String keys = dump.replaceAll("=\\{[^}]*\\}", "");   // keys only: values legitimately carry the bound attempt data
        assertFalse(keys.contains(id), "raw handle in a key");
        assertFalse(keys.contains(PHONE), "phone in a key");
        assertFalse(keys.contains("77011234567"));
    }

    @Test void optionalFieldsMayBeAbsent() {
        String id = tx.create(new NativeTransactions.Txn(PHONE, "zangar-client", "zangar://callback", CHALLENGE, null, null, null), 120);
        var t = tx.get(id);
        assertEquals("", t.state());
        assertEquals("", t.nonce());
    }

    @Test void pkceChallengeMustBeS256Shaped() {
        assertTrue(NativeTransactions.CHALLENGE.matcher(CHALLENGE).matches());
        for (String bad : new String[]{"short", CHALLENGE + "x", CHALLENGE.substring(1) + "+", "", " " + CHALLENGE.substring(1)}) {
            assertFalse(NativeTransactions.CHALLENGE.matcher(bad).matches(), bad);
        }
    }

    @Test void appControlledFieldsAreBounded() {
        assertTrue(NativeTransactions.boundedOrNull(null));
        assertTrue(NativeTransactions.boundedOrNull("x".repeat(256)));
        assertFalse(NativeTransactions.boundedOrNull("x".repeat(257)));
    }
}
