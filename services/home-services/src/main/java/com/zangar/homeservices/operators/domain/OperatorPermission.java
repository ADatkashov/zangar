package com.zangar.homeservices.operators.domain;

/** What a Control operator may do. Endpoints check permissions, never role names. */
public enum OperatorPermission {
    ADMINS_MANAGE, AUDIT_READ, CLIENTS_READ, CLIENTS_ADDRESSES_READ, CLIENTS_BLOCK, ORDERS_READ, DISPUTES_RESOLVE, FINANCE_READ, FINANCE_WRITE, CATALOG_WRITE, ANALYTICS_READ, CHAT_REVIEW, PARTNERS_MANAGE,
    MARKETING_READ, MARKETING_WRITE, MARKETING_APPROVE, MARKETING_BUDGET,
    /** The owner's separate confirmation of anything that would spend money. */
    MARKETING_SPEND_CONFIRM, PARTNER_LEADS, SECURITY_READ, SECURITY_MANAGE,
    VERIFICATION_READ, VERIFICATION_MANAGE
}
