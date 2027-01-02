package com.zangar.beauty.partner.domain;

/** Assigns the platform role {@code pro} to one account. It never adds or removes any other role. */
public interface ProRoleGranter {
    /** False when no identity provider is configured; then requests stay pending. */
    boolean configured();

    /** True when the account now holds the role (also when it already did). Never throws for provider failures. */
    boolean grantPro(String userId);
}
