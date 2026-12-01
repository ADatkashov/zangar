package kz.zangar.identity.otp;

import java.util.Map;

/**
 * The only state OTP logic needs. In Keycloak it is backed by SingleUseObjectProvider (shared by all instances through the
 * database/cache, with TTL expiry). Never a JVM-local map: with several Keycloak instances that would break one-time use.
 */
public interface AtomicStore {
    void put(String key, long ttlSeconds, Map<String, String> value);

    /** Atomically removes and returns the value: with concurrent callers exactly one gets it. */
    Map<String, String> take(String key);

    /** Atomically creates a marker; false when it already exists. */
    boolean putIfAbsent(String key, long ttlSeconds);

    boolean contains(String key);

    Map<String, String> get(String key);
}
