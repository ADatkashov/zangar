package com.zangar.platformcore.companies.domain;

import java.util.List;
import java.util.UUID;

/** A company identity. Its status follows from its profiles; only deactivation and merging are decisions. */
public record Company(UUID id, String name, boolean nameOverridden, boolean deactivated, UUID mergedInto,
        String published, int version) {

    public enum Status { ACTIVE, DEACTIVATED, MERGED, ERASED, WITHDRAWN }

    public Status status(List<Profile> profiles) {
        if (profiles.stream().anyMatch(p -> p.state() == Profile.State.LIVE)) {
            return deactivated ? Status.DEACTIVATED : Status.ACTIVE;
        }
        if (mergedInto != null) {
            return Status.MERGED;
        }
        return profiles.stream().anyMatch(p -> p.state() == Profile.State.ERASED) ? Status.ERASED : Status.WITHDRAWN;
    }

    /** A new company for a profile, under the profile's own id when that is still free. */
    public static UUID idFor(String domain, UUID profileId, boolean profileIdTaken) {
        return profileIdTaken ? UUID.nameUUIDFromBytes(("zangar:company:" + domain + ":" + profileId)
                .getBytes(java.nio.charset.StandardCharsets.UTF_8)) : profileId;
    }
}
