package com.zangar.beauty.partner.domain;

public final class ProRoleStatus {
    public static final String GRANTED = "granted";
    public static final String PENDING = "pending";
    /** The account was linked while it held the role, so Beauty never had to assign it. */
    public static final String NOT_REQUESTED = "not_requested";

    private ProRoleStatus() {}
}
