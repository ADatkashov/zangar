package com.zangar.homeservices.home.domain;

import java.util.Arrays;
import java.util.Optional;

/** The blocks of the customer Home screen. The wire and database code is the lower-case name. */
public enum HomeSectionKey {
    BANNERS("banners"), CATEGORIES("categories"), POPULAR("popular"), MASTERS("masters"), SEASONAL("seasonal"),
    OFFERS("offers"), RECOMMENDED("recommended"), RECENT("recent"), REPEAT("repeat"), NEW("new");

    private final String code;

    HomeSectionKey(String code) {
        this.code = code;
    }

    public String code() { return code; }

    public static Optional<HomeSectionKey> of(String code) {
        return Arrays.stream(values()).filter(k -> k.code.equals(code)).findFirst();
    }
}
