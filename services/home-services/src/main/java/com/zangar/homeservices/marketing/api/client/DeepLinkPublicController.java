package com.zangar.homeservices.marketing.api.client;

import com.zangar.homeservices.marketing.application.DeepLinkModels.Resolved;
import com.zangar.homeservices.marketing.application.DeepLinkService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/**
 * Public: a link is opened before the person signs in. Nothing about the caller is read or stored. Who came from a campaign is
 * reported separately, after sign-in, through {@code /api/v1/me/marketing/attribution}.
 */
@RestController
@RequestMapping("/api/v1/links")
class DeepLinkPublicController {
    record EventBody(@NotNull @Pattern(regexp = "open|install") String kind,
            @NotNull @Pattern(regexp = "android|ios|web") String platform) {}

    private final DeepLinkService links;

    DeepLinkPublicController(DeepLinkService links) {
        this.links = links;
    }

    @GetMapping("/{code}")
    Resolved resolve(@PathVariable String code) {
        return links.resolve(code);
    }

    @PostMapping("/{code}/events")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void count(@PathVariable String code, @Valid @RequestBody EventBody body) {
        links.count(code, body.platform(), body.kind());
    }
}
