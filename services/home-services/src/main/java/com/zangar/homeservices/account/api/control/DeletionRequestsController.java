package com.zangar.homeservices.account.api.control;

import com.zangar.homeservices.account.application.DeletionRequestQueryService;
import com.zangar.homeservices.account.application.DeletionRequestQueryService.DeletionRequestPage;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Privacy requests: the account deletions people asked for. */
@RestController
@RequestMapping("/api/v1/control/security")
class DeletionRequestsController {
    private final DeletionRequestQueryService service;

    DeletionRequestsController(DeletionRequestQueryService service) {
        this.service = service;
    }

    @GetMapping("/deletion-requests")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'SECURITY_READ')")
    DeletionRequestPage page(@RequestParam(required = false) String status, @RequestParam(defaultValue = "50") int limit,
                             @RequestParam(defaultValue = "0") int offset) {
        return service.page(status, limit, offset);
    }
}
