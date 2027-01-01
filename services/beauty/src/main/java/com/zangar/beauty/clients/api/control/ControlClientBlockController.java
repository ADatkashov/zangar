package com.zangar.beauty.clients.api.control;

import com.zangar.beauty.clients.application.ClientBlockService;
import com.zangar.beauty.clients.domain.ClientBlock;
import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.web.ApiException;
import com.zangar.beauty.web.PageQuery;
import com.zangar.beauty.web.PageResult;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Client block in Beauty, the same paths and permission as in Home Services. The subject is the Keycloak sub. */
@RestController
@Routed(Routed.By.PRIMARY)
public class ControlClientBlockController {
    private static final String BLOCK = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CLIENTS_BLOCK')";

    private final ClientBlockService blocks;

    ControlClientBlockController(ClientBlockService blocks) {
        this.blocks = blocks;
    }

    public record BlockRequest(@NotBlank @Size(max = 500) String reason) {}

    public record UnblockRequest(@Size(max = 500) String reason) {}

    @GetMapping("/api/v1/control/clients/blocked")
    @PreAuthorize(BLOCK)
    PageResult<ClientBlock> blocked(@RequestParam(defaultValue = "0") int page,
                                    @RequestParam(defaultValue = "20") int size) {
        return blocks.list(new PageQuery(page, size));
    }

    @PostMapping("/api/v1/control/clients/{subject}/block")
    @PreAuthorize(BLOCK)
    ClientBlock block(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject,
                      @Valid @RequestBody BlockRequest body) {
        return blocks.block(jwt, checked(subject), body.reason());
    }

    @PostMapping("/api/v1/control/clients/{subject}/unblock")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize(BLOCK)
    void unblock(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject,
                 @Valid @RequestBody(required = false) UnblockRequest body) {
        blocks.unblock(jwt, checked(subject), body == null ? null : body.reason());
    }

    private static String checked(String subject) {
        if (subject.isBlank() || subject.length() > 128) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "A client subject up to 128 characters is required");
        }
        return subject;
    }
}
