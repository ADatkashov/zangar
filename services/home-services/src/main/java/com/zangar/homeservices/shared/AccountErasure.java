package com.zangar.homeservices.shared;

import java.util.Optional;

/** What the account module does for a deletion decided by the platform (ADR-025). Called on the primary shard. */
public interface AccountErasure {
    /** A reason code against erasing this person now, or empty. */
    Optional<String> obstacle(String subject);

    /** Removes the person's own data on every shard, inside the caller's transaction on the primary. Repeatable. */
    void purge(String subject);

    /** Ends the shared Identity sign-in. Only for a person the platform has erased. */
    void disableSignIn(String subject);
}
