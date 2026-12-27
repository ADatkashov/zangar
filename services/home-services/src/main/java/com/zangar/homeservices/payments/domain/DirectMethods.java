package com.zangar.homeservices.payments.domain;

import java.util.List;

/** Ways a client can pay a business directly (ADR 019). */
public final class DirectMethods {
    private DirectMethods() {}

    public static final String REGEX = "kaspi_qr|remote|cash|card_pos|other";
    public static final List<String> KINDS = List.of("kaspi_qr", "remote", "cash", "card_pos", "other");
}
