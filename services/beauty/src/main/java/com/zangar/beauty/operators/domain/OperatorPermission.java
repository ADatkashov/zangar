package com.zangar.beauty.operators.domain;

/** What a Control operator may do in Beauty (names of ADR-016). Endpoints check permissions, never role names. */
public enum OperatorPermission {
    ADMINS_MANAGE, AUDIT_READ, ORDERS_READ, CLIENTS_BLOCK, CATALOG_WRITE, ANALYTICS_READ
}
