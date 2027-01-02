package com.zangar.homeservices.verticals.application;

import com.zangar.homeservices.verticals.application.VerticalViews.*;
import com.zangar.homeservices.verticals.infrastructure.VerticalRepository;
import com.zangar.homeservices.catalog.domain.CatalogLanguage;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Which directions of the super app a city offers, and Control's settings for them. */
@Service
public class VerticalService {
    private final VerticalRepository repo;
    private final ControlEventLog audit;

    VerticalService(VerticalRepository repo, ControlEventLog audit) {
        this.repo = repo;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    public Verticals offered(String city, String lang) {
        String language = CatalogLanguage.of(lang);
        requireCity(repo.activeCity(city));
        return new Verticals(repo.offered(city, language));
    }

    @Transactional(readOnly = true)
    public VerticalList settings() {
        return new VerticalList(repo.settings(null));
    }

    @Transactional
    public VerticalSettings save(Jwt actor, String code, VerticalInput in) {
        if (!repo.lock(code)) throw new ApiException(HttpStatus.NOT_FOUND, "vertical_not_found", "Vertical not found");
        List<String> cities = in.cities().stream().distinct().sorted().toList();
        cities.forEach(c -> requireCity(repo.cityExists(c)));
        repo.update(code, in, actor.getSubject());
        repo.replaceCities(code, cities);
        audit.record(actor, "vertical.update", code);
        return repo.settings(code).getFirst();
    }

    private static void requireCity(boolean found) {
        if (!found) throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
    }
}
