package com.zangar.homeservices.payments.api.client;

import com.zangar.homeservices.payments.application.client.ClientPaymentMethods;
import com.zangar.homeservices.payments.application.client.ClientPaymentViews.MethodView;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
class ClientPaymentMethodController {

    record CreateMethodInput(@NotBlank @Size(max = 40) String brand, @NotBlank @Pattern(regexp = "\\d{4}") String last4) {}

    private final ClientPaymentMethods methods;

    ClientPaymentMethodController(ClientPaymentMethods methods) {
        this.methods = methods;
    }

    @GetMapping("/me/payment-methods")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<MethodView> methods(@AuthenticationPrincipal Jwt jwt) {
        return methods.methods(jwt.getSubject());
    }

    @PostMapping("/me/payment-methods")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.CREATED)
    MethodView createMethod(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CreateMethodInput in) {
        return methods.createMethod(jwt.getSubject(), in.brand(), in.last4());
    }

    @DeleteMapping("/me/payment-methods/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void deleteMethod(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        methods.deleteMethod(jwt.getSubject(), id);
    }
}
