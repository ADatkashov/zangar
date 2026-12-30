package com.zangar.beauty.global.application;

import com.zangar.beauty.global.infrastructure.GlobalViews;
import com.zangar.beauty.shared.GlobalSwitches;
import com.zangar.beauty.shared.PushRestrictions;
import com.zangar.beauty.shared.SalonCities;
import com.zangar.beauty.web.ApiException;
import java.util.Optional;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** What the rest of the service asks of the received projections. */
@Component
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
class GlobalProjections implements SalonCities, PushRestrictions {
    private final GlobalViews views;

    private final GlobalSwitches switches;

    GlobalProjections(GlobalViews views, GlobalSwitches switches) {
        this.views = views;
        this.switches = switches;
    }

    @Override
    public Optional<String> timeZoneOf(String slug) {
        if (!switches.cities() || !views.citiesReceived()) {
            return Optional.empty();
        }
        return Optional.of(views.city(slug).filter(GlobalViews.City::active).orElseThrow(() -> new ApiException(
                HttpStatus.BAD_REQUEST, "unknown_city", "The city is unknown or not active")).timeZone());
    }

    @Override
    public boolean blocks(String subject, String app, UUID deviceId) {
        return views.pushBlocked(subject, app, deviceId);
    }
}
