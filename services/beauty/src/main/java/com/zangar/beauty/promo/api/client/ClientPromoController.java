package com.zangar.beauty.promo.api.client;

import com.zangar.beauty.promo.application.PromoCodeEntryService;
import com.zangar.beauty.promo.application.PromoService;
import com.zangar.beauty.promo.application.PromoSwitch;
import com.zangar.beauty.promo.domain.PromoQuote;
import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.shared.Shards;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** A client previews, applies and removes a salon's code. */
@RestController
@Routed(Routed.By.APPOINTMENT)
public class ClientPromoController {
    private final PromoCodeEntryService entry;
    private final PromoService promos;
    private final PromoSwitch feature;
    private final Shards shards;

    public ClientPromoController(PromoCodeEntryService entry, PromoService promos, PromoSwitch feature, Shards shards) {
        this.entry = entry;
        this.promos = promos;
        this.feature = feature;
        this.shards = shards;
    }

    public record PromoAvailability(boolean enabled) {}

    public record QuoteRequest(@NotBlank @Size(max = 32) String code,
                               @NotEmpty @Size(max = 10) List<@NotNull UUID> serviceIds) {}

    public record CodeWrite(@NotBlank @Size(max = 32) String code) {}

    @GetMapping("/api/v1/consumer/promo-availability")
    @Routed(Routed.By.PRIMARY)
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PromoAvailability availability(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authorization) {
        return new PromoAvailability(feature.enabled(authorization));
    }

    @PostMapping("/api/v1/consumer/promo-quote")
    @Routed(Routed.By.IN_HANDLER)
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PromoQuote quote(@AuthenticationPrincipal Jwt jwt,
                     @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authorization,
                     @Valid @RequestBody QuoteRequest body) {
        var services = body.serviceIds().stream().distinct().toList();
        return shards.owner("SELECT city_id FROM service_offer WHERE id = ?",
                () -> entry.quote(authorization, jwt.getSubject(), body.code(), services), services.getFirst());
    }

    @PutMapping("/api/v1/consumer/appointments/{id}/promo")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PromoQuote apply(@AuthenticationPrincipal Jwt jwt,
                     @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authorization,
                     @PathVariable UUID id, @Valid @RequestBody CodeWrite body) {
        return entry.apply(authorization, jwt.getSubject(), id, body.code());
    }

    /** Allowed with the flag off too: the client may always take its own code back. */
    @DeleteMapping("/api/v1/consumer/appointments/{id}/promo")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    void remove(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        promos.remove(jwt.getSubject(), id);
    }
}
