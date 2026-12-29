package com.zangar.dbrouting.migration;

import java.util.List;

/** Outcome for one target; {@code migrations} are "history:version description" entries. */
public record TargetReport(String target, Status status, List<String> migrations, String error) {
    public enum Status {
        /** Preflight passed; {@code migrations} are pending. */
        PENDING,
        APPLIED,
        FAILED,
        /** Not touched because another target failed. */
        SKIPPED
    }
}
