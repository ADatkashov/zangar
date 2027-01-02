package com.zangar.homeservices.settings.application;

import java.util.List;

/** The push template catalogue, channels and delivery numbers. */
public final class NotificationSettingsModels {
    private NotificationSettingsModels() {}

    /** {@code noteCode} names the note for clients to localize; {@code note} is the English text. */
    public record Channel(String key, String status, String note, String noteCode) {}

    public record TemplateRow(String code, String app, String event, String category, boolean highPriority, boolean silent, List<String> locales, List<String> channels) {}

    public record Delivery(long devices, long queued, long accepted, long dead, long suppressed, String lastAcceptedAt) {}

    public record Settings(List<Channel> channels, Delivery delivery, int templateTotal, List<TemplateRow> templates, int offset, int limit) {}
}
