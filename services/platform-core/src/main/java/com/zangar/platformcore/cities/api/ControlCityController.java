package com.zangar.platformcore.cities.api;

import com.zangar.platformcore.cities.application.CityDirectory;
import com.zangar.platformcore.cities.application.CityImport;
import com.zangar.platformcore.cities.domain.City;
import com.zangar.platformcore.cities.domain.CityRecord;
import com.zangar.platformcore.cities.domain.Region;
import com.zangar.platformcore.web.ControlAccess;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Control: any operator reads the directory, only the module's admins change it. */
@RestController
@RequestMapping("/api/v1/control")
@ConditionalOnProperty(name = "zangar.core.cities.enabled", havingValue = "true")
public class ControlCityController {
    private final CityDirectory directory;
    private final CityImport imports;
    private final ControlAccess access;

    ControlCityController(CityDirectory directory, CityImport imports, @Qualifier("cityAccess") ControlAccess access) {
        this.directory = directory;
        this.imports = imports;
        this.access = access;
    }

    record NewCity(String slug, City.Details details) { }

    record CityUpdate(int version, City.Details details) { }

    @GetMapping("/cities")
    List<CityRecord> list(@AuthenticationPrincipal Jwt token) {
        access.operator(token);
        return directory.list();
    }

    @GetMapping("/cities/{id}")
    CityRecord get(@AuthenticationPrincipal Jwt token, @PathVariable UUID id) {
        access.operator(token);
        return directory.get(id);
    }

    @GetMapping("/cities/{id}/audit")
    List<Map<String, Object>> history(@AuthenticationPrincipal Jwt token, @PathVariable UUID id) {
        access.admin(token);
        return directory.history(id);
    }

    @PostMapping("/cities")
    @ResponseStatus(HttpStatus.CREATED)
    CityRecord create(@AuthenticationPrincipal Jwt token, @RequestBody NewCity request) {
        String actor = access.admin(token);
        return directory.create(actor, request.slug(), required(request.details()));
    }

    @PutMapping("/cities/{id}")
    CityRecord update(@AuthenticationPrincipal Jwt token, @PathVariable UUID id, @RequestBody CityUpdate request) {
        String actor = access.admin(token);
        return directory.update(actor, id, request.version(), required(request.details()));
    }

    @GetMapping("/regions")
    List<Region> regions(@AuthenticationPrincipal Jwt token) {
        access.operator(token);
        return directory.regions();
    }

    @PostMapping("/regions")
    @ResponseStatus(HttpStatus.CREATED)
    Region createRegion(@AuthenticationPrincipal Jwt token, @RequestBody Region request) {
        return directory.createRegion(access.admin(token), request);
    }

    @PutMapping("/regions/{id}")
    Region renameRegion(@AuthenticationPrincipal Jwt token, @PathVariable UUID id, @RequestBody Region request) {
        return directory.renameRegion(access.admin(token), id, request);
    }

    @PostMapping("/city-imports")
    CityImport.Report importCities(@AuthenticationPrincipal Jwt token, @RequestBody CityImport.Export export) {
        return imports.apply(access.admin(token), export);
    }

    @PostMapping("/city-imports/verify")
    CityImport.Difference verify(@AuthenticationPrincipal Jwt token, @RequestBody CityImport.Export export) {
        access.admin(token);
        return imports.verify(export);
    }

    @PostMapping("/city-imports/{id}/rollback")
    CityImport.Rollback rollback(@AuthenticationPrincipal Jwt token, @PathVariable UUID id) {
        return imports.rollback(access.admin(token), id);
    }

    private static City.Details required(City.Details details) {
        if (details == null) {
            throw new com.zangar.platformcore.web.ApiException(HttpStatus.BAD_REQUEST, "validation_failed",
                    "Request validation failed");
        }
        return details;
    }
}
