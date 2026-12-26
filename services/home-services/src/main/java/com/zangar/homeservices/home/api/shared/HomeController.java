package com.zangar.homeservices.home.api.shared;

import com.zangar.homeservices.home.application.HomeService;
import com.zangar.homeservices.home.application.HomeViews.*;
import java.util.List;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/**
 * The customer Home screen and what it links to. Public guest reads: anonymous callers get the default (or requested) city without
 * personal data; a consumer token personalizes city, unread count, favourites, history and repeat orders.
 */
@RestController
@RequestMapping("/api/v1")
class HomeController {
    private final HomeService home;

    HomeController(HomeService home) {
        this.home = home;
    }

    @GetMapping("/me/home")
    HomeView home(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "ru") String lang,
                  @RequestParam(name = "city", required = false) String city,
                  @RequestParam(required = false) List<UUID> recent) {
        return home.home(me(jwt), lang, city, recent);
    }

    @GetMapping("/me/home/sections/{key}")
    SectionPage section(@AuthenticationPrincipal Jwt jwt, @PathVariable String key, @RequestParam(defaultValue = "ru") String lang,
                        @RequestParam(required = false) String city, @RequestParam(required = false) List<UUID> recent,
                        @RequestParam(defaultValue = "0") int page, @RequestParam(defaultValue = "20") int size) {
        return home.section(me(jwt), key, lang, city, recent, page, size);
    }

    @GetMapping("/me/catalog/masters/{id}")
    MasterProfile master(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestParam(defaultValue = "ru") String lang,
                         @RequestParam(required = false) String city) {
        return home.master(me(jwt), id, lang, city);
    }

    private static String me(Jwt jwt) {
        return jwt == null ? "" : jwt.getSubject();
    }
}
