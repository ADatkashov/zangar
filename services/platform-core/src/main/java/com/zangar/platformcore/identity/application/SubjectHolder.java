package com.zangar.platformcore.identity.application;

import java.util.Set;

/** Another module that keeps a person's role in a domain: it can hold a deletion open and is told when it happens. */
public interface SubjectHolder {
    /** Domains in which this person still holds a role. */
    Set<String> domainsHolding(String subject);

    /** Removes the person; safe to repeat. */
    void forget(String subject);
}
