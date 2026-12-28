package com.zangar.beauty.oversight.domain;

import java.util.Locale;

/** What Control can suspend, with the audit vocabulary of each. */
public enum ModerationTarget {
    PARTNER, SPECIALIST, SERVICE;

    public String code() { return name().toLowerCase(Locale.ROOT); }
}
