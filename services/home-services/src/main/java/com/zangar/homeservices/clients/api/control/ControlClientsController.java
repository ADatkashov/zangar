package com.zangar.homeservices.clients.api.control;

import com.zangar.homeservices.analytics.application.ReportCsv;
import com.zangar.homeservices.clients.application.ClientBlockService;
import com.zangar.homeservices.clients.application.ClientDirectoryService;
import com.zangar.homeservices.clients.application.ClientDtos.*;
import com.zangar.homeservices.restrictions.application.RestrictionDtos;
import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.nio.charset.StandardCharsets;
import java.time.OffsetDateTime;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control client directory and block (slots 010-014). Permissions per ADR-016/017; the subject is the Keycloak sub. */
@RestController
@RequestMapping("/api/v1/control/clients")
class ControlClientsController {
    record BlockRequest(@NotBlank @Size(max = 500) String reason, @Size(max = 500) String partyNote, OffsetDateTime expiresAt) {}

    record UnblockRequest(@Size(max = 500) String reason) {}

    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CLIENTS_READ')";
    private static final String ADDRESSES = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CLIENTS_ADDRESSES_READ')";
    private static final String BLOCK = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CLIENTS_BLOCK')";

    private final ClientDirectoryService directory;
    private final ClientBlockService blocks;

    ControlClientsController(ClientDirectoryService directory, ClientBlockService blocks) {
        this.directory = directory;
        this.blocks = blocks;
    }

    @GetMapping("/export")
    @PreAuthorize(READ)
    ResponseEntity<byte[]> export(@AuthenticationPrincipal Jwt jwt) {
        ClientDirectoryService.Export out = directory.export(jwt);
        return ResponseEntity.ok().contentType(new MediaType("text", "csv", StandardCharsets.UTF_8))
                .header("Content-Disposition", "attachment; filename=\"clients.csv\"")
                .header("X-Report-Rows", String.valueOf(out.rows().size()))
                .header("X-Report-Truncated", String.valueOf(out.truncated()))
                .header("Cache-Control", "no-store")
                .body(ReportCsv.render(out.header(), out.rows()));
    }

    @GetMapping("/blocked")
    @PreAuthorize(READ)
    BlockedPage blocked(@RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        paging(limit, offset);
        return directory.blocked(limit, offset);
    }

    @GetMapping("/{subject}")
    @PreAuthorize(READ)
    ClientOverview overview(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject) {
        return directory.overview(jwt, subject(subject));
    }

    @GetMapping("/{subject}/orders")
    @PreAuthorize(READ)
    ClientOrderPage orders(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject,
                           @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        paging(limit, offset);
        return directory.orders(jwt, subject(subject), limit, offset);
    }

    @GetMapping("/{subject}/addresses")
    @PreAuthorize(ADDRESSES)
    ClientAddressPage addresses(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject,
                                @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        paging(limit, offset);
        return directory.addresses(jwt, subject(subject), limit, offset);
    }

    @GetMapping("/{subject}/feedback")
    @PreAuthorize(READ)
    ClientFeedbackPage feedback(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject,
                                @RequestParam(defaultValue = "reviews") String kind,
                                @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        paging(limit, offset);
        if (!kind.equals("reviews") && !kind.equals("disputes")) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_clients_query", "kind must be reviews or disputes");
        }
        return directory.feedback(jwt, subject(subject), kind, limit, offset);
    }

    @PostMapping("/{subject}/block")
    @PreAuthorize(BLOCK)
    Block block(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject, @Valid @RequestBody BlockRequest body) {
        if (body.reason().isBlank()) throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "A reason is required");
        return blocks.block(jwt, subject(subject), new RestrictionDtos.Terms(body.reason(), body.partyNote(), body.expiresAt()));
    }

    @PostMapping("/{subject}/unblock")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize(BLOCK)
    void unblock(@AuthenticationPrincipal Jwt jwt, @PathVariable String subject, @Valid @RequestBody(required = false) UnblockRequest body) {
        blocks.unblock(jwt, subject(subject), body == null ? null : body.reason());
    }

    private static String subject(String raw) {
        if (raw.isBlank() || raw.length() > 128) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_clients_query", "A client subject up to 128 characters is required");
        }
        return raw;
    }

    private static void paging(int limit, int offset) {
        if (limit < 1 || limit > 100 || offset < 0) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_clients_query", "limit 1-100 and offset >= 0 are required");
        }
    }
}
