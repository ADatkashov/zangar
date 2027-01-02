package com.zangar.beauty.operators.domain;

import static com.zangar.beauty.operators.domain.OperatorPermission.ANALYTICS_READ;
import static com.zangar.beauty.operators.domain.OperatorPermission.CATALOG_WRITE;
import static com.zangar.beauty.operators.domain.OperatorPermission.CLIENTS_BLOCK;
import static com.zangar.beauty.operators.domain.OperatorPermission.ORDERS_READ;

import java.util.Arrays;
import java.util.EnumSet;
import java.util.Optional;
import java.util.Set;

/** ADR-016 operator roles. The wire/database code is the lower-case name. */
public enum OperatorRole {
    SUPER_ADMIN("super_admin", EnumSet.allOf(OperatorPermission.class)), // hardcode-ok: the one definition of the code
    SUPPORT("support", EnumSet.of(ORDERS_READ, CLIENTS_BLOCK)),
    FINANCE("finance", EnumSet.of(ORDERS_READ)),
    CATALOG("catalog", EnumSet.of(CATALOG_WRITE, ORDERS_READ)),
    ANALYST("analyst", EnumSet.of(ANALYTICS_READ, ORDERS_READ));

    private final String code;
    private final Set<OperatorPermission> permissions;

    OperatorRole(String code, Set<OperatorPermission> permissions) {
        this.code = code;
        this.permissions = permissions;
    }

    public String code() { return code; }

    public boolean allows(OperatorPermission permission) { return permissions.contains(permission); }

    public static Optional<OperatorRole> fromCode(String code) {
        return Arrays.stream(values()).filter(r -> r.code.equals(code)).findFirst();
    }
}
