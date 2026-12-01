package kz.zangar.identity.otp;

import java.time.Clock;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/** Test double with the same atomicity contract as SingleUseObjectProvider (take = atomic remove, TTL via the injected clock). */
final class MemoryStore implements AtomicStore {
    private record Entry(Map<String, String> value, long expiresAt) {}
    private final ConcurrentHashMap<String, Entry> map = new ConcurrentHashMap<>();
    private final Clock clock;
    MemoryStore(Clock clock) { this.clock = clock; }

    private Entry live(String k) {
        Entry e = map.get(k);
        if (e != null && e.expiresAt <= clock.millis()) { map.remove(k, e); return null; }
        return e;
    }
    @Override public void put(String k, long ttl, Map<String, String> v) { map.put(k, new Entry(Map.copyOf(v), clock.millis() + ttl * 1000)); }
    @Override public Map<String, String> take(String k) {
        Entry e = map.remove(k);
        return e == null || e.expiresAt <= clock.millis() ? null : e.value;   // immutable, like SingleUseObjectProvider
    }
    @Override public boolean putIfAbsent(String k, long ttl) {
        live(k);
        return map.putIfAbsent(k, new Entry(Map.of(), clock.millis() + ttl * 1000)) == null;
    }
    @Override public boolean contains(String k) { return live(k) != null; }
    @Override public Map<String, String> get(String k) { Entry e = live(k); return e == null ? null : e.value; }   // immutable as well
    String dump() { return map.toString(); }
}
