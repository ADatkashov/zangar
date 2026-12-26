package com.zangar.homeservices.home.application;

import com.zangar.homeservices.catalog.application.StorefrontChanged;
import com.zangar.homeservices.home.application.HomeAdminViews.*;
import com.zangar.homeservices.home.domain.HomeSectionKey;
import com.zangar.homeservices.home.infrastructure.HomeLayoutRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ApiException;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Which blocks Home shows, in what order, how many cards and when: in common, or for one city. */
@Service
public class HomeLayoutService {
    private final HomeLayoutRepository repo;
    private final ControlEventLog audit;
    private final ApplicationEventPublisher events;

    HomeLayoutService(HomeLayoutRepository repo, ControlEventLog audit, ApplicationEventPublisher events) {
        this.repo = repo;
        this.audit = audit;
        this.events = events;
    }

    @Transactional(readOnly = true)
    public LayoutView layout(String city) {
        requireCity(city);
        boolean overridden = city != null && repo.overridden(city);
        return new LayoutView(city, overridden, repo.sections(overridden ? city : ""));
    }

    @Transactional
    public LayoutView save(Jwt actor, String city, LayoutInput in) {
        requireCity(city);
        check(in.sections());
        repo.lock();
        repo.delete(city == null ? "" : city);
        for (int i = 0; i < in.sections().size(); i++) repo.insert(city, i + 1, in.sections().get(i), actor.getSubject());
        changed(actor, "home.layout.update", city == null ? "common" : city);
        return new LayoutView(city, city != null, repo.sections(city == null ? "" : city));
    }

    /** Removes a city's own layout: it follows the common one again. */
    @Transactional
    public void reset(Jwt actor, String city) {
        if (city == null) throw HomeAdminRules.invalid("A city is required");
        requireCity(city);
        repo.lock();
        repo.delete(city);
        changed(actor, "home.layout.reset", city);
    }

    private void check(List<SectionSetting> sections) {
        Set<String> keys = new HashSet<>();
        for (SectionSetting s : sections) {
            if (HomeSectionKey.of(s.key()).isEmpty() || !keys.add(s.key())) throw HomeAdminRules.invalid("Unknown or repeated block");
            HomeAdminRules.window(s.startsAt(), s.endsAt());
        }
        if (keys.size() != HomeSectionKey.values().length) throw HomeAdminRules.invalid("Every block must be listed once");
    }

    private void requireCity(String city) {
        if (city != null && !repo.cityExists(city)) throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
    }

    private void changed(Jwt actor, String action, Object resource) {
        audit.record(actor, action, resource);
        events.publishEvent(new StorefrontChanged());
    }
}
