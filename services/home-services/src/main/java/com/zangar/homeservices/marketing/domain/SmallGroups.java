package com.zangar.homeservices.marketing.domain;

/**
 * Small-group suppression for analytics: a figure that describes 1 to {@code MINIMUM - 1} people is withheld (null), so a
 * report cannot point at one person. Zero is shown: it describes nobody.
 */
public final class SmallGroups {
    private SmallGroups() {}

    public static final int MINIMUM = 5;

    public static boolean small(long people) {
        return people > 0 && people < MINIMUM;
    }

    /** {@code value} unless the group of people behind it is small. */
    public static Long guard(long value, long people) {
        return small(people) ? null : value;
    }

    /** A count of people. */
    public static Long count(long people) {
        return guard(people, people);
    }

    /** {@code part} of {@code whole} people; withheld when the part or its complement is small, or the whole is below the minimum. */
    public static Long part(long part, long whole) {
        return small(part) || small(whole - part) || small(whole) ? null : part;
    }

    /** {@code part / whole} in basis points, under the same rule; null without a population. */
    public static Long shareBps(long part, long whole) {
        return whole == 0 || part(part, whole) == null ? null : part * 10_000 / whole;
    }
}
