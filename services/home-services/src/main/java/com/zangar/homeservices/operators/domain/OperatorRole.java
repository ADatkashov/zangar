package com.zangar.homeservices.operators.domain;

import java.util.Arrays;
import java.util.EnumSet;
import java.util.Optional;
import java.util.Set;
import static com.zangar.homeservices.operators.domain.OperatorPermission.*;

/** ADR-016 operator roles. The wire/database code is the lower-case name. */
public enum OperatorRole {
    SUPER_ADMIN("super_admin", EnumSet.allOf(OperatorPermission.class)),
    SUPPORT("support", EnumSet.of(CLIENTS_READ, CLIENTS_ADDRESSES_READ, CLIENTS_BLOCK, ORDERS_READ, DISPUTES_RESOLVE, CHAT_REVIEW, MARKETING_READ)),
    FINANCE("finance", EnumSet.of(FINANCE_READ, FINANCE_WRITE, ORDERS_READ, CLIENTS_READ, MARKETING_READ, MARKETING_BUDGET)),
    CATALOG("catalog", EnumSet.of(CATALOG_WRITE, ORDERS_READ, MARKETING_READ, MARKETING_WRITE, MARKETING_APPROVE)),
    ANALYST("analyst", EnumSet.of(ANALYTICS_READ, ORDERS_READ, CLIENTS_READ, MARKETING_READ)),
    MARKETING_ADMIN("marketing_admin", EnumSet.of(MARKETING_READ, MARKETING_WRITE, MARKETING_APPROVE, MARKETING_BUDGET, PARTNER_LEADS)),
    MARKETING_MANAGER("marketing_manager", EnumSet.of(MARKETING_READ, MARKETING_WRITE, PARTNER_LEADS)),
    MARKETING_ANALYST("marketing_analyst", EnumSet.of(MARKETING_READ));

    private final String code;
    private final Set<OperatorPermission> permissions;

    OperatorRole(String code, Set<OperatorPermission> permissions) {
        this.code = code;
        this.permissions = permissions;
    }

    public String code() { return code; }

    public Set<OperatorPermission> permissions() { return permissions; }

    public boolean allows(OperatorPermission permission) { return permissions.contains(permission); }

    public static Optional<OperatorRole> fromCode(String code) {
        return Arrays.stream(values()).filter(r -> r.code.equals(code)).findFirst();
    }
}
