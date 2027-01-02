package com.zangar.platformcore.companies.domain;

import java.util.List;
import java.util.regex.Pattern;

/** What a domain reports about its profile. Members are Identity subjects; their domain roles stay in the domain. */
public record ProfileData(String name, String citySlug, boolean active, List<String> members) {
    public static final int MAX_MEMBERS = 1000;
    private static final Pattern SLUG = Pattern.compile("[a-z][a-z-]{1,39}");
    private static final Pattern SUBJECT = Pattern.compile("[A-Za-z0-9_.:@-]{1,128}");

    public ProfileData {
        members = members == null ? List.of() : members.stream().map(m -> m == null ? "" : m).distinct().sorted()
                .toList();
    }

    public boolean valid() {
        return name != null && !name.isBlank() && name.length() <= 200
                && (citySlug == null || SLUG.matcher(citySlug).matches())
                && members.size() <= MAX_MEMBERS && members.stream().allMatch(m -> SUBJECT.matcher(m).matches());
    }
}
