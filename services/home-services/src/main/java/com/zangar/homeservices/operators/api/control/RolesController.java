package com.zangar.homeservices.operators.api.control;

import com.zangar.homeservices.operators.application.RoleCatalog;
import com.zangar.homeservices.operators.application.RoleCatalog.RoleView;
import java.util.List;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Read-only view of who may do what; roles are changed in the code, not here. */
@RestController
@RequestMapping("/api/v1/control/security")
class RolesController {
    private final RoleCatalog catalog;

    RolesController(RoleCatalog catalog) {
        this.catalog = catalog;
    }

    @GetMapping("/roles")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'SECURITY_READ')")
    List<RoleView> roles() {
        return catalog.roles();
    }
}
