package com.zangar.homeservices.booking.application;

import java.util.List;

/** The order rules as Control reads them. */
public final class PolicyViews {
    private PolicyViews() {}

    public record Change(String at, String actor) {}

    public record Policy(int decisionWindowMinutes, int minLeadMinutes, int version, String updatedAt, String updatedBy, List<Change> journal) {}
}
