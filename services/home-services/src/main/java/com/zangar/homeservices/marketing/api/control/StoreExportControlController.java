package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.StoreExportModels.Check;
import com.zangar.homeservices.marketing.application.StoreExportModels.Export;
import com.zangar.homeservices.marketing.application.control.StoreExportService;
import com.zangar.homeservices.web.ControlQuery;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Store and landing page texts: validation and export, both read only. */
@RestController
@RequestMapping("/api/v1/control/marketing/content")
class StoreExportControlController {
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    private final StoreExportService export;

    StoreExportControlController(StoreExportService export) {
        this.export = export;
    }

    @GetMapping("/export")
    @PreAuthorize(MARKETING_READ)
    Export export(@RequestParam(required = false) String target, @RequestParam(required = false) String city,
            @RequestParam(required = false) String vertical) {
        return export.export(target, ControlQuery.blankToNull(city), ControlQuery.blankToNull(vertical));
    }

    @GetMapping("/{id}/check")
    @PreAuthorize(MARKETING_READ)
    Check check(@PathVariable UUID id, @RequestParam(required = false) String target) {
        return export.check(id, target);
    }
}
