package com.zangar.beauty.clientcontact.api.client;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.clientcontact.application.ContactErasure;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.IN_HANDLER)
public class ClientContactController {
    private final ContactErasure erasure;

    public ClientContactController(ContactErasure erasure) {
        this.erasure = erasure;
    }

    /** Salons stop seeing the caller's name and phone on every booking made so far. */
    @DeleteMapping("/api/v1/consumer/client-contact")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> erase(@AuthenticationPrincipal Jwt jwt) {
        erasure.eraseMine(jwt.getSubject());
        return ResponseEntity.noContent().build();
    }
}
