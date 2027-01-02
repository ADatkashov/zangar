package com.zangar.beauty.appointment.application;

import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * Configurable booking rules ({@code zangar.booking.*}). The values are platform defaults; per-salon policies
 * would need their own table.
 */
@Component
public class BookingSettings {
    private final Duration minLead;
    private final Duration cancelWindow;
    private final Duration startEarlyWindow;
    private final Duration pendingTtl;
    private final int maxLivePerConsumer;

    BookingSettings(
            @Value("${zangar.booking.min-lead:PT30M}") Duration minLead,
            @Value("${zangar.booking.cancel-window:PT0S}") Duration cancelWindow,
            @Value("${zangar.booking.start-early-window:PT30M}") Duration startEarlyWindow,
            @Value("${zangar.booking.pending-ttl:PT0S}") Duration pendingTtl,
            @Value("${zangar.booking.max-live-per-consumer:10}") int maxLivePerConsumer) {
        if (minLead.isNegative() || cancelWindow.isNegative() || startEarlyWindow.isNegative() || pendingTtl.isNegative()
                || maxLivePerConsumer < 1) {
            throw new IllegalStateException("zangar.booking.* must not be negative and max-live-per-consumer must be at least 1");
        }
        this.minLead = minLead;
        this.cancelWindow = cancelWindow;
        this.startEarlyWindow = startEarlyWindow;
        this.pendingTtl = pendingTtl;
        this.maxLivePerConsumer = maxLivePerConsumer;
    }

    /** How long before its start a consumer can still book or move a visit. */
    public Duration minLead() { return minLead; }

    /** A confirmed visit cannot be cancelled or moved by the consumer closer to its start than this. */
    public Duration cancelWindow() { return cancelWindow; }

    /** How early a visit may be started or completed. */
    public Duration startEarlyWindow() { return startEarlyWindow; }

    /** Age after which an unanswered request expires; zero means it expires only when its time has come. */
    public Duration pendingTtl() { return pendingTtl; }

    public int maxLivePerConsumer() { return maxLivePerConsumer; }
}
