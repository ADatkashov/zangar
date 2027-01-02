package com.zangar.platformcore.companies.domain;

import java.util.List;
import java.util.UUID;

/** A domain's own tenant of a company; {@code profileId} is the domain's partner id, unchanged. */
public record Profile(String domain, UUID profileId, UUID companyId, UUID originCompanyId, ProfileData data,
        State state, boolean synced, int version) {

    public enum State { LIVE, WITHDRAWN, ERASED }

    public static final List<String> DOMAINS = List.of("home", "beauty");

    public Profile movedTo(UUID target) {
        return new Profile(domain, profileId, target, originCompanyId, data, state, synced, version + 1);
    }

    /** The row of the import checksum. */
    public static List<String> checksumRow(UUID profileId, ProfileData data) {
        return List.of(profileId.toString(), data.citySlug() == null ? "" : data.citySlug(),
                Boolean.toString(data.active()), data.name(), String.join(",", data.members()));
    }
}
