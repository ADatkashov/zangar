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
import com.zangar.homeservices.marketing.application.ConsentModels.Membership;
import com.zangar.homeservices.marketing.application.ConsentModels.Update;
import com.zangar.homeservices.marketing.domain.Audience;
import com.zangar.homeservices.marketing.domain.QuietHours;
import com.zangar.homeservices.marketing.infrastructure.AudienceMemberRepository;
import com.zangar.homeservices.marketing.infrastructure.ConsentRepository;

/**
 * Marketing consent is opt-in: no row means NOT granted. Every change is written to an append-only history (subject hashed),
 * and delivery preferences (quiet hours, weekly cap) are the customer's own. Always available: it is never behind a feature flag.
 */
@Service
public class ConsentService {
    private final ConsentRepository repository;
    private final MarketingEventService events;
    private final AudienceMemberRepository members;

    private final GlobalSync global;

    ConsentService(ConsentRepository repository, MarketingEventService events, AudienceMemberRepository members, GlobalSync global) {
        this.global = global;
        this.members = members;
        this.repository = repository;
        this.events = events;
    }

    public Consent get(String subject) {
        return get(Audience.CLIENT, subject);
    }

    public Consent get(Audience audience, String subject) {
        boolean push = stored(audience, subject, "push");
        boolean sms = stored(audience, subject, "sms");
        boolean email = stored(audience, subject, "email");
        DeliveryPref pref = deliveryPref(audience, subject);
        return new Consent(push, sms, email, pref.quietStartMinute(), pref.quietEndMinute(), pref.maxPerWeek());
    }

    /** In force: the weekly limit is narrowed by the strictest one the platform published for the audience. */
    DeliveryPref deliveryPref(Audience audience, String subject) {
        DeliveryPref own = storedPref(audience, subject);
        return new DeliveryPref(own.quietStartMinute(), own.quietEndMinute(),
                Math.min(own.maxPerWeek(), repository.weeklyCap(audience, subject)));
    }

    /**
     * Minutes until the person may be messaged again as this audience as far as quiet hours go: their window here (the
     * default one until they choose) together with the one the platform published. 0 outside both.
     */
    public int quietMinutesLeft(Audience audience, String subject, int minuteOfDay) {
        DeliveryPref own = storedPref(audience, subject);
        List<QuietHours.Window> windows = new ArrayList<>();
        windows.add(new QuietHours.Window(own.quietStartMinute(), own.quietEndMinute()));
        repository.publishedQuiet(audience, subject).ifPresent(windows::add);
        return QuietHours.minutesUntilAllEnd(windows, minuteOfDay);
    }

    private DeliveryPref storedPref(Audience audience, String subject) {
        return repository.deliveryPref(audience, subject).orElse(DeliveryPref.DEFAULT);
    }

    @Transactional
    public Consent update(String subject, Update u, String source) {
        return update(Audience.CLIENT, subject, u, source);
    }

    /** Specialists and business users have push only: nothing sends them SMS or email, so no such consent is collected. */
    @Transactional
    public Consent update(Audience audience, String subject, Update u, String source) {
        return update(audience, subject, u, null, source);
    }

    /**
     * {@code membership} adds the person to this audience for a direction another service owns. It is kept only while their
     * push consent is on and removed when they withdraw it.
     */
    @Transactional
    public Consent update(Audience audience, String subject, Update u, Membership membership, String source) {
        if (u.push() == null && u.sms() == null && u.email() == null && u.quietStartMinute() == null
                && u.quietEndMinute() == null && u.maxPerWeek() == null && membership == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Nothing to update");
        }
        if (audience != Audience.CLIENT && (u.sms() != null || u.email() != null)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Only push consent exists for this audience");
        }
        set(audience, subject, "push", u.push(), source);
        set(audience, subject, "sms", u.sms(), source);
        set(audience, subject, "email", u.email(), source);
        if (u.quietStartMinute() != null || u.quietEndMinute() != null || u.maxPerWeek() != null) {
            savePreferences(audience, subject, u);
        }
        if (audience != Audience.CLIENT) {
            keepMembership(audience, subject, membership);
        }
        return get(audience, subject);
    }

    private void keepMembership(Audience audience, String subject, Membership membership) {
        if (!stored(audience, subject, "push")) {
            members.delete(audience, subject);
        } else if (membership != null) {
            members.save(audience, subject, membership.direction(), membership.city());
        }
    }

    private void savePreferences(Audience audience, String subject, Update u) {
        DeliveryPref cur = storedPref(audience, subject);
        int start = u.quietStartMinute() == null ? cur.quietStartMinute() : u.quietStartMinute();
        int end = u.quietEndMinute() == null ? cur.quietEndMinute() : u.quietEndMinute();
        int cap = u.maxPerWeek() == null ? cur.maxPerWeek() : u.maxPerWeek();
        if (start < 0 || start > 1439 || end < 0 || end > 1439 || cap < 0 || cap > 7) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid delivery preferences");
        }
        repository.saveDeliveryPref(audience, subject, new DeliveryPref(start, end, cap));
        if (u.maxPerWeek() != null) repository.lift(audience, subject, "limit", "maxPerWeek");
        if (u.quietStartMinute() != null || u.quietEndMinute() != null) {
            repository.lift(audience, subject, "quiet", "quietStartMinute");
            repository.lift(audience, subject, "quiet", "quietEndMinute");
        }
        global.changed(GlobalSync.Record.DELIVERY_PREF, subject + ":" + audience.name());
    }

    /** Aggregates only. */
    public List<ChannelStats> stats(Audience audience) {
        return repository.stats(audience);
    }

    boolean pushGranted(Audience audience, String subject) {
        return repository.sendable(audience, subject, "push");
    }

    /** True when the customer may be contacted on the channel right now (consent only; quiet hours and caps are applied by the sender). */
    public boolean granted(String subject, String channel) {
        return repository.sendable(Audience.CLIENT, subject, channel);
    }

    /** The stored consent less what the platform withdrew. Only push exists for specialists and business users. */
    private boolean stored(Audience audience, String subject, String channel) {
        if (audience != Audience.CLIENT && !"push".equals(channel)) return false;
        return repository.granted(audience, subject, channel);
    }

    private void set(Audience audience, String subject, String channel, Boolean value, String source) {
        if (value == null) return;
        boolean before = stored(audience, subject, channel);
        repository.save(audience, subject, channel, value);
        if (value) repository.lift(audience, subject, "marketing", channel);
        if (before != value) {
            repository.addHistory(audience, events.hash(subject), channel, value, source);
            global.consent(subject, audience.name(), channel, value);
        }
    }
}
