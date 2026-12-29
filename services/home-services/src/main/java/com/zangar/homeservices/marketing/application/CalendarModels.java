package com.zangar.homeservices.marketing.application;

import java.util.List;
import java.util.UUID;

/** The marketing calendar: everything with a publication period, in one list. */
public final class CalendarModels {
    private CalendarModels() {}

    /** type: campaign | promo_code | banner. A null start or end means the window is open on that side. */
    public record CalendarItem(String type, UUID id, String title, String startsAt, String endsAt, String status, String channel) {}

    public record Calendar(String from, String to, List<CalendarItem> items, boolean truncated) {}
}
