package com.zangar.aitower.governance.domain;

/** Anything except NONE needs the owner's approval of that exact operation before it can be dispatched. */
public enum Risk {
    NONE, PAID, CLOUD_RESOURCE, PRODUCTION, IRREVERSIBLE_MIGRATION, DATA_DELETION, FINANCIAL, PRIVILEGE_ESCALATION
}
