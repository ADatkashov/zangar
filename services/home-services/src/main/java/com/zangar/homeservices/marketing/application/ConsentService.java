package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.shared.GlobalSync;
import com.zangar.homeservices.web.ApiException;
import java.util.ArrayList;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.ConsentModels.ChannelStats;
import com.zangar.homeservices.marketing.application.ConsentModels.Consent;
import com.zangar.homeservices.marketing.application.ConsentModels.DeliveryPref;
import com.zangar.homeservices.marketing.application.ConsentModels.Update;
import com.zangar.homeservices.marketing.domain.QuietHours;
import com.zangar.homeservices.marketing.infrastructure.ConsentRepository;

/**
 * Marketing consent is opt-in: no row means NOT granted. Every change is written to an append-only history (subject hashed),
 * and delivery preferences (quiet hours, weekly cap) are the customer's own. Always available: it is never behind a feature flag.
 */
@Service
public class ConsentService {
    private final ConsentRepository repository;
    private final MarketingEventService events;

    private final GlobalSync global;

    ConsentService(ConsentRepository repository, MarketingEventService events, GlobalSync global) {
        this.global = global;
        this.repository = repository;
        this.events = events;
    }

    public Consent get(String subject) {
        boolean push = repository.granted(subject, "push");
        boolean sms = repository.granted(subject, "sms");
        boolean email = repository.granted(subject, "email");
        DeliveryPref pref = deliveryPref(subject);
        return new Consent(push, sms, email, pref.quietStartMinute(), pref.quietEndMinute(), pref.maxPerWeek());
    }

    /** In force: the weekly limit is narrowed by the strictest one the platform published. */
    DeliveryPref deliveryPref(String subject) {
        DeliveryPref own = stored(subject);
        return new DeliveryPref(own.quietStartMinute(), own.quietEndMinute(),
                Math.min(own.maxPerWeek(), repository.weeklyCap(subject)));
    }

    /**
     * Minutes until the person may be messaged again as far as quiet hours go: their window here (the default one until
     * they choose) together with the one the platform published. 0 outside both.
     */
    public int quietMinutesLeft(String subject, int minuteOfDay) {
        DeliveryPref own = stored(subject);
        List<QuietHours.Window> windows = new ArrayList<>();
        windows.add(new QuietHours.Window(own.quietStartMinute(), own.quietEndMinute()));
        repository.publishedQuiet(subject).ifPresent(windows::add);
        return QuietHours.minutesUntilAllEnd(windows, minuteOfDay);
    }

    private DeliveryPref stored(String subject) {
        return repository.deliveryPref(subject).orElse(DeliveryPref.DEFAULT);
    }

    @Transactional
    public Consent update(String subject, Update u, String source) {
        if (u.push() == null && u.sms() == null && u.email() == null && u.quietStartMinute() == null
                && u.quietEndMinute() == null && u.maxPerWeek() == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Nothing to update");
        }
        set(subject, "push", u.push(), source);
        set(subject, "sms", u.sms(), source);
        set(subject, "email", u.email(), source);
        if (u.quietStartMinute() != null || u.quietEndMinute() != null || u.maxPerWeek() != null) {
            DeliveryPref cur = stored(subject);
            int start = u.quietStartMinute() == null ? cur.quietStartMinute() : u.quietStartMinute();
            int end = u.quietEndMinute() == null ? cur.quietEndMinute() : u.quietEndMinute();
            int cap = u.maxPerWeek() == null ? cur.maxPerWeek() : u.maxPerWeek();
            if (start < 0 || start > 1439 || end < 0 || end > 1439 || cap < 0 || cap > 7) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid delivery preferences");
            }
            repository.saveDeliveryPref(subject, start, end, cap);
            if (u.maxPerWeek() != null) repository.lift(subject, "limit", "maxPerWeek");
            if (u.quietStartMinute() != null || u.quietEndMinute() != null) {
                repository.lift(subject, "quiet", "quietStartMinute");
                repository.lift(subject, "quiet", "quietEndMinute");
            }
            global.changed(GlobalSync.Record.DELIVERY_PREF, subject + ":CLIENT");
        }
        return get(subject);
    }

    /** Aggregates only. */
    public List<ChannelStats> stats() {
        return repository.stats();
    }

    boolean pushGranted(String subject) {
        return repository.sendable(subject, "push");
    }

    /** True when the customer may be contacted on the channel right now (consent only; quiet hours and caps are applied by the sender). */
    public boolean granted(String subject, String channel) {
        return repository.sendable(subject, channel);
    }

    private void set(String subject, String channel, Boolean value, String source) {
        if (value == null) return;
        boolean before = repository.granted(subject, channel);
        repository.save(subject, channel, value);
        if (value) repository.lift(subject, "marketing", channel);
        if (before != value) {
            repository.addHistory(events.hash(subject), channel, value, source);
            global.consent(subject, channel, value);
        }
    }
}
