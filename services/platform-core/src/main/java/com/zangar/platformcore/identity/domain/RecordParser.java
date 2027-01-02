package com.zangar.platformcore.identity.domain;

import static com.zangar.platformcore.identity.domain.Fields.require;

import java.time.Instant;
import java.util.UUID;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.node.JsonNodeFactory;
import tools.jackson.databind.node.ObjectNode;

/** The payload contract of each record kind, version 1. Unknown fields are ignored and never stored. */
public final class RecordParser {
    private RecordParser() { }

    public static IdentityRecord parse(RecordKind kind, String id, JsonNode in, Instant sentAt) {
        require(id != null && !id.isBlank() && id.length() <= 200);
        String subject = Fields.text(in, "subject", 128);
        Instant changedAt = Fields.time(in, "changedAt", sentAt);
        ObjectNode out = JsonNodeFactory.instance.objectNode();
        out.put("subject", subject);
        out.put("changedAt", changedAt.toString());
        switch (kind) {
            case PROFILE -> profile(id, subject, in, out);
            case ADDRESS -> address(id, in, out);
            case OPERATOR -> operator(id, subject, in, out);
            case DEVICE -> device(id, in, out);
            case DELIVERY_PREF -> deliveryPref(id, subject, in, out);
        }
        return new IdentityRecord(kind, id, subject, out, changedAt);
    }

    private static void profile(String id, String subject, JsonNode in, ObjectNode out) {
        require(id.equals(subject));
        copy(in, out, "displayName", 60);
        copy(in, out, "surname", 60);
        copy(in, out, "city", 80);
        copy(in, out, "avatarKey", 200);
    }

    private static void address(String id, JsonNode in, ObjectNode out) {
        require(isUuid(id));
        out.put("street", Fields.text(in, "street", 200));
        copy(in, out, "label", 40);
        copy(in, out, "apartment", 20);
        copy(in, out, "entrance", 40);
        copy(in, out, "floor", 40);
        copy(in, out, "comment", 300);
        Double latitude = Fields.coordinate(in, "latitude", 90);
        Double longitude = Fields.coordinate(in, "longitude", 180);
        require((latitude == null) == (longitude == null));
        if (latitude != null) {
            out.put("latitude", latitude);
            out.put("longitude", longitude);
        }
    }

    private static void operator(String id, String subject, JsonNode in, ObjectNode out) {
        require(id.equals(subject));
        out.put("displayName", Fields.text(in, "displayName", 80));
        String role = Fields.text(in, "role", 40);
        require(role.matches("[a-z][a-z_]{1,39}"));
        out.put("role", role);
        out.put("active", Fields.flag(in, "active"));
    }

    private static void device(String id, JsonNode in, ObjectNode out) {
        String app = Fields.oneOf(in, "app", Fields.APPS);
        String installation = Fields.text(in, "installationId", 36);
        require(isUuid(installation) && id.equals(app + ":" + installation));
        String token = Fields.text(in, "token", 2048);
        require(token.length() >= 20);
        out.put("app", app);
        out.put("installationId", installation);
        out.put("token", token);
        out.put("platform", Fields.oneOf(in, "platform", java.util.Set.of("android", "ios")));
        out.put("locale", Fields.oneOf(in, "locale", java.util.Set.of("ru", "kk", "en")));
    }

    private static void deliveryPref(String id, String subject, JsonNode in, ObjectNode out) {
        String audience = Fields.oneOf(in, "audience", Fields.AUDIENCES);
        require(id.equals(subject + ":" + audience));
        out.put("audience", audience);
        out.put("quietStartMinute", Fields.number(in, "quietStartMinute", 0, 1439));
        out.put("quietEndMinute", Fields.number(in, "quietEndMinute", 0, 1439));
        out.put("maxPerWeek", Fields.number(in, "maxPerWeek", 0, 7));
    }

    private static void copy(JsonNode in, ObjectNode out, String field, int max) {
        String value = Fields.optionalText(in, field, max);
        if (value != null) {
            out.put(field, value);
        }
    }

    public static boolean isDeviceId(String id) {
        int colon = id.indexOf(':');
        return colon > 0 && Fields.APPS.contains(id.substring(0, colon)) && isUuid(id.substring(colon + 1));
    }

    private static boolean isUuid(String value) {
        try {
            return UUID.fromString(value).toString().equals(value);
        } catch (IllegalArgumentException e) {
            return false;
        }
    }
}
