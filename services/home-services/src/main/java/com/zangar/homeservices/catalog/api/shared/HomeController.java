package com.zangar.homeservices.catalog.api.shared;

import com.zangar.homeservices.catalog.application.HomeService;
import com.zangar.homeservices.catalog.application.HomeViews.HomeView;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The client Home screen. Public: a consumer token personalizes it. */
@RestController
@RequestMapping("/api/v1")
class HomeController {
    private final HomeService home;

    HomeController(HomeService home) {
        this.home = home;
    }

    /**
     * Public guest read: anonymous callers get the default (or requested) city with unread 0 and no
     * favourite flags; a consumer token personalizes city, unread count and favourite flags as before.
     */
    @GetMapping("/me/home")
    HomeView home(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "ru") String lang,
                  @RequestParam(name = "city", required = false) String cityParam) {
        return home.home(jwt == null ? "" : jwt.getSubject(), lang, cityParam);
    }
}
