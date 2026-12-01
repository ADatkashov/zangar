package kz.zangar.identity.otp;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;
import java.util.concurrent.atomic.AtomicLong;

final class MutableClock extends Clock {
    private final AtomicLong now = new AtomicLong(1_800_000_000_000L);
    void advanceSeconds(long s) { now.addAndGet(s * 1000); }
    @Override public ZoneId getZone() { return ZoneId.of("UTC"); }
    @Override public Clock withZone(ZoneId zone) { return this; }
    @Override public long millis() { return now.get(); }
    @Override public Instant instant() { return Instant.ofEpochMilli(now.get()); }
}
