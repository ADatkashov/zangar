package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.ConsentModels.ChannelStats;
import com.zangar.homeservices.marketing.application.ConsentModels.Consent;
import com.zangar.homeservices.marketing.application.ConsentModels.DeliveryPref;
import com.zangar.homeservices.marketing.application.ConsentModels.Update;
import com.zangar.homeservices.marketing.infrastructure.ConsentRepository;

/**
 * Marketing consent is opt-in: no row means NOT granted. Every change is written to an append-only history (subject hashed),
 * and delivery preferences (quiet hours, weekly cap) are the customer's own. Always available: it is never behind a feature flag.
 */
@Service
public class ConsentService {
    private final ConsentRepository repository;
    private final MarketingEventService events;

    ConsentService(ConsentRepository repository, MarketingEventService events) {
        this.repository = repository;
        this.events = events;
    }

    public Consent get(String subject) {
        boolean push = granted(subject, "push");
        boolean sms = granted(subject, "sms");
        boolean email = granted(subject, "email");
        DeliveryPref pref = deliveryPref(subject);
        return new Consent(push, sms, email, pref.quietStartMinute(), pref.quietEndMinute(), pref.maxPerWeek());
    }

    DeliveryPref deliveryPref(String subject) {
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
            Consent cur = get(subject);
            int start = u.quietStartMinute() == null ? cur.quietStartMinute() : u.quietStartMinute();
            int end = u.quietEndMinute() == null ? cur.quietEndMinute() : u.quietEndMinute();
            int cap = u.maxPerWeek() == null ? cur.maxPerWeek() : u.maxPerWeek();
            if (start < 0 || start > 1439 || end < 0 || end > 1439 || cap < 0 || cap > 7) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid delivery preferences");
            }
            repository.saveDeliveryPref(subject, start, end, cap);
        }
        return get(subject);
    }

    /** Aggregates only. */
    public List<ChannelStats> stats() {
        return repository.stats();
    }

    boolean pushGranted(String subject) {
        return repository.pushGranted(subject);
    }

    /** True when the customer may be contacted on the channel right now (consent only; quiet hours and caps are applied by the sender). */
    public boolean granted(String subject, String channel) {
        return repository.granted(subject, channel);
    }

    private void set(String subject, String channel, Boolean value, String source) {
        if (value == null) return;
        boolean before = granted(subject, channel);
        repository.save(subject, channel, value);
        if (before != value) {
            repository.addHistory(events.hash(subject), channel, value, source);
        }
    }
}
