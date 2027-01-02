package com.zangar.beauty.realtime.application;

import com.zangar.beauty.realtime.domain.Signal;
import com.zangar.beauty.realtime.domain.SignalPage;
import com.zangar.beauty.realtime.infrastructure.SignalRepository;
import com.zangar.beauty.realtime.domain.Audience;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.regex.Pattern;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Cursor polling over the appointment history (the replay half of ADR-021; there is no socket, which needs a
 * signal table with triggers). The cursor stays behind events younger than the settle time, so those are sent
 * again with the next request and the client drops them by id; a late commit is therefore never skipped.
 */
@Service
public class SignalReplay {
    private static final int MAX_EVENTS = 200;
    private static final Pattern CURSOR = Pattern.compile("[0-9]{1,18}");

    private final SignalRepository signals;
    private final Clock clock;
    private final Duration settle;

    SignalReplay(SignalRepository signals, Clock clock, @Value("${zangar.realtime.settle:PT30S}") Duration settle) {
        this.signals = signals;
        this.clock = clock;
        this.settle = settle;
    }

    @Transactional(readOnly = true)
    public SignalPage since(Audience scope, Object owner, String cursor) {
        long settled = signals.settled(clock.instant().minus(settle));
        if (cursor == null || cursor.isBlank()) return new SignalPage(List.of(), Long.toString(settled), false);
        if (!CURSOR.matcher(cursor).matches()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_cursor", "The cursor is not valid");
        }
        long from = Long.parseLong(cursor);
        List<Signal> events = signals.after(scope, owner, from, MAX_EVENTS + 1);
        if (events.size() > MAX_EVENTS) return new SignalPage(List.of(), Long.toString(settled), true);
        return new SignalPage(events, Long.toString(Math.max(from, settled)), false);
    }
}
