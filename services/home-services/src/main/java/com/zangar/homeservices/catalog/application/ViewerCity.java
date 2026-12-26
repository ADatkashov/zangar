package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.catalog.infrastructure.ViewerCityRepository;
import com.zangar.homeservices.shared.Defaults;
import org.springframework.stereotype.Component;

/** The city of the caller's profile, or the default one. */
@Component
public class ViewerCity {
    private final ViewerCityRepository repo;

    ViewerCity(ViewerCityRepository repo) {
        this.repo = repo;
    }

    public String slug(String subject) {
        return repo.profileCity(subject).orElse(Defaults.CITY);
    }
}
