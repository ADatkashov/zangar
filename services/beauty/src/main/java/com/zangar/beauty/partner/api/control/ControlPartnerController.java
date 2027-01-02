package com.zangar.beauty.partner.api.control;

import com.zangar.beauty.web.ApiException;
import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.partner.application.ControlPartnerService;
import com.zangar.beauty.partner.application.PartnerCreate;
import com.zangar.beauty.partner.domain.PartnerView;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@Routed(Routed.By.IN_HANDLER)
public class ControlPartnerController {
    private final Shards shards;
    private final ControlPartnerService partners;

    public ControlPartnerController(ControlPartnerService partners, Shards shards) {
        this.shards = shards;
        this.partners = partners;
    }

    @PostMapping("/api/v1/control/partners")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')")
    ResponseEntity<PartnerView> create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody PartnerCreate body) {
        var created = shards.city(body.city(), () -> shards.locked("beauty.member." + body.memberSubject(), () -> {
            // The same account may already run a salon on another shard.
            if (shards.several() && shards.find(Routed.By.MEMBER.cityQuery(), body.memberSubject()).isPresent()) {
                throw new ApiException(HttpStatus.CONFLICT, "partner_member_exists", "Partner member already exists");
            }
            return partners.create(jwt, body);
        }));
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }
}
