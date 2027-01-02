package com.zangar.homeservices.restrictions.application;

import java.util.Optional;

/**
 * Implemented by the module that enforces one kind of restriction, so that expiry and an accepted appeal end the
 * enforcement itself and not only its record.
 */
public interface RestrictedSubjects {
    SubjectType type();

    /** The subject id of this kind that belongs to the signed-in account, if any. */
    Optional<String> ownedBy(String account);

    /** Ends the enforcement. Idempotent. False, changing nothing, when this shard does not hold it. */
    boolean release(String subjectId);
}
