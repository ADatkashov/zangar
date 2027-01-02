package com.zangar.beauty.promo.domain;

/** A promo cannot be applied. The code is a stable machine value the apps localise; never contains personal data. */
public final class PromoRejection extends RuntimeException {
    private final String code;

    public PromoRejection(String code, String message) {
        super(message);
        this.code = code;
    }

    public String code() {
        return code;
    }
}
