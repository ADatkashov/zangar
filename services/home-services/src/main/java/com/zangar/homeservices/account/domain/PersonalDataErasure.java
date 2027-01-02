package com.zangar.homeservices.account.domain;

/**
 * A module's own part of an account deletion, run inside the deletion transaction before the request is completed. It must
 * be repeatable, and it aborts the deletion by throwing.
 */
public interface PersonalDataErasure {
    void erase(String subject);
}
