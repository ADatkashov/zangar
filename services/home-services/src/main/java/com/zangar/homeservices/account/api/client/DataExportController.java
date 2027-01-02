package com.zangar.homeservices.account.api.client;

import com.zangar.homeservices.account.application.DataExportService;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;

/** The signed-in user downloads their own data. POST: each export is counted and recorded. */
@RestController
class DataExportController {
    private final DataExportService service;

    DataExportController(DataExportService service) { this.service = service; }

    @PostMapping("/api/v1/me/data-export")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<DataExportService.Export> export(@AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore())
                .header("Content-Disposition", "attachment; filename=\"zangar-my-data.json\"")
                .body(service.export(jwt.getSubject(), jwt.getClaimAsString("sid")));
    }
}
