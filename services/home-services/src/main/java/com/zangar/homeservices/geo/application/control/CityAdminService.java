package com.zangar.homeservices.geo.application.control;

import com.zangar.homeservices.geo.application.control.CityAdminModels.CityAdminView;
import com.zangar.homeservices.geo.application.control.CityAdminModels.CityCreate;
import com.zangar.homeservices.geo.application.control.CityAdminModels.CityInput;
import com.zangar.homeservices.geo.domain.GeoBox;
import com.zangar.homeservices.geo.infrastructure.CityAdminRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control city directory and audited updates (097-098). */
@Service
public class CityAdminService {
    private final CityAdminRepository cities;

    CityAdminService(CityAdminRepository cities) {
        this.cities = cities;
    }

    public List<CityAdminView> cities() {
        return cities.all();
    }

    @Transactional
    public CityAdminView create(Jwt actor, CityCreate in) {
        GeoBox.validate(in.centerLat(), in.centerLon(), in.south(), in.west(), in.north(), in.east());
        if (cities.insert(in) == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "city_exists", "City already exists");
        }
        cities.audit(actor, "city.create", in.slug());
        return cities.one(in.slug());
    }

    @Transactional
    public CityAdminView update(Jwt actor, String slug, CityInput in) {
        GeoBox.validate(in.centerLat(), in.centerLon(), in.south(), in.west(), in.north(), in.east());
        if (cities.update(slug, in) == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }
        cities.audit(actor, "city.update", slug);
        return cities.one(slug);
    }
}
