package com.zangar.homeservices.notifications.application;

import java.util.List;
import java.util.UUID;

/** The notification feed of one role. */
public final class FeedModels {
    private FeedModels() {}

    public record Item(long id, UUID bookingId, String serviceTitle, String action, String status, String at, boolean read, String orderNumber, String street, String apartment, String detail) {}

    public record Feed(long unread, List<Item> items) {}
}
