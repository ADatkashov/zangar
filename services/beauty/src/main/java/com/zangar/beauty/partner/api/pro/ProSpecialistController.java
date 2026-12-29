package com.zangar.beauty.partner.api.pro;

import com.zangar.beauty.partner.domain.InviteCode;
import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.partner.application.AvailabilityWrite;
import com.zangar.beauty.partner.application.InviteAccept;
import com.zangar.beauty.partner.application.ProSpecialistService;
import com.zangar.beauty.partner.application.SpecialistLinkService;
import com.zangar.beauty.partner.domain.InviteAcceptance;
import com.zangar.beauty.partner.domain.MeView;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@Routed(Routed.By.SPECIALIST)
public class ProSpecialistController {
    private final Shards shards;
    private final ProSpecialistService specialists;

    private final SpecialistLinkService links;

    public ProSpecialistController(ProSpecialistService specialists, SpecialistLinkService links, Shards shards) {
        this.shards = shards;
        this.specialists = specialists;
        this.links = links;
    }

    @PostMapping("/api/v1/pro/invite/accept")
    @Routed(Routed.By.IN_HANDLER)
    @PreAuthorize("hasAnyAuthority('ROLE_consumer','ROLE_pro')")
    InviteAcceptance acceptInvite(@AuthenticationPrincipal Jwt jwt, Authentication authentication,
                                  @Valid @RequestBody InviteAccept body) {
        boolean holdsProRole = authentication.getAuthorities().stream().anyMatch(a -> a.getAuthority().equals("ROLE_pro"));
        return acceptOnInviteShard(jwt, body, holdsProRole);
    }

    /**
     * One account serves one salon, on whichever shard: under a per-account lock, an employment on another shard is
     * released (or refused when active) before the code is redeemed on the shard that issued it.
     */
    private InviteAcceptance acceptOnInviteShard(Jwt jwt, InviteAccept body, boolean holdsProRole) {
        String subject = jwt.getSubject();
        return shards.locked("beauty.member." + subject, () -> {
            if (!shards.several()) {
                return links.accept(jwt, body, holdsProRole);
            }
            var issuer = shards.find("SELECT city_id FROM specialist_invite WHERE code_hash = ?",
                    InviteCode.hash(body.code()));
            String target = issuer.orElse(shards.primary());
            if (issuer.isPresent()) {
                var employer = shards.find(Routed.By.SPECIALIST.cityQuery(), subject);
                employer.filter(code -> !code.equals(target)).ifPresent(code -> shards.on(code, () -> {
                    links.releaseFormerEmployment(subject);
                    return null;
                }));
            }
            return shards.on(target, () -> links.accept(jwt, body, holdsProRole));
        });
    }

    @GetMapping("/api/v1/pro/me")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    MeView me(@AuthenticationPrincipal Jwt jwt) {
        return specialists.me(jwt);
    }

    @PutMapping("/api/v1/pro/availability")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<Void> availability(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AvailabilityWrite body) {
        specialists.setAvailability(jwt, body);
        return ResponseEntity.noContent().build();
    }
}
