package com.zangar.homeservices.verticals.api.shared;

import com.zangar.homeservices.verticals.application.VerticalService;
import com.zangar.homeservices.verticals.application.VerticalViews.Verticals;
import org.springframework.web.bind.annotation.*;

/** The directions the super app offers in a city. Public guest read. */
@RestController
@RequestMapping("/api/v1/verticals")
class VerticalController {
    private final VerticalService verticals;

    VerticalController(VerticalService verticals) {
        this.verticals = verticals;
    }

    @GetMapping
    Verticals verticals(@RequestParam String city, @RequestParam(defaultValue = "ru") String lang) {
        return verticals.offered(city, lang);
    }
}
