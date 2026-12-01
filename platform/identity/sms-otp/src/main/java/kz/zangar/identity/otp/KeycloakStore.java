package kz.zangar.identity.otp;

import java.util.Map;
import org.keycloak.models.SingleUseObjectProvider;

/** AtomicStore backed by Keycloak's SingleUseObjectProvider: shared across instances, TTL-expiring (this is the OTP cleanup). */
public final class KeycloakStore implements AtomicStore {
    private final SingleUseObjectProvider p;

    public KeycloakStore(SingleUseObjectProvider p) { this.p = p; }

    @Override public void put(String key, long ttlSeconds, Map<String, String> value) { p.put(key, ttlSeconds, value); }
    @Override public Map<String, String> take(String key) {
        Map<String, String> v = p.remove(key);   // Keycloak returns an unmodifiable map: hand out a private copy
        return v == null ? null : new java.util.HashMap<>(v);
    }
    @Override public boolean putIfAbsent(String key, long ttlSeconds) { return p.putIfAbsent(key, ttlSeconds); }
    @Override public boolean contains(String key) { return p.contains(key); }
    @Override public Map<String, String> get(String key) {
        Map<String, String> v = p.get(key);
        return v == null ? null : new java.util.HashMap<>(v);
    }
}
