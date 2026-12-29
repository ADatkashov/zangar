package com.zangar.homeservices.operators.domain;

/** What a Control operator may do. Endpoints check permissions, never role names. */
public enum OperatorPermission {
    ADMINS_MANAGE, AUDIT_READ, CLIENTS_READ, CLIENTS_ADDRESSES_READ, CLIENTS_BLOCK, ORDERS_READ, DISPUTES_RESOLVE, FINANCE_READ, FINANCE_WRITE, CATALOG_WRITE, ANALYTICS_READ, CHAT_REVIEW, PARTNERS_MANAGE, SECURITY_READ, SECURITY_MANAGE
}
