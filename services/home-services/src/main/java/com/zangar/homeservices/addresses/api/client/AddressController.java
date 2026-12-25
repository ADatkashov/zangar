package com.zangar.homeservices.addresses.api.client;

import com.zangar.homeservices.addresses.application.AddressModels.AddressInput;
import com.zangar.homeservices.addresses.application.AddressModels.AddressView;
import com.zangar.homeservices.addresses.application.AddressService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Saved addresses of the signed-in user. The owner always comes from the token; ids of other users are indistinguishable from missing. */
@RestController
@RequestMapping("/api/v1/me/addresses")
class AddressController {
    private final AddressService service;

    AddressController(AddressService service) { this.service = service; }

    @GetMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<AddressView> list(@AuthenticationPrincipal Jwt jwt) { return service.list(jwt.getSubject()); }

    /** Create or replace by client-generated id: a retry is idempotent. 201 when created, 200 when replaced. */
    @PutMapping("/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<AddressView> put(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody AddressInput body) {
        var r = service.put(jwt.getSubject(), id, body);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @DeleteMapping("/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> delete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        service.delete(jwt.getSubject(), id);
        return ResponseEntity.noContent().build();
    }
}
