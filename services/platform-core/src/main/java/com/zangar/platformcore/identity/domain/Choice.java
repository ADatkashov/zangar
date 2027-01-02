package com.zangar.platformcore.identity.domain;

import static com.zangar.platformcore.identity.domain.Fields.require;

import java.time.Instant;
import java.util.Set;
import tools.jackson.databind.JsonNode;

/**
 * One act of a person: a marketing consent (scope = audience, name = channel) or a notification preference (scope =
 * app, name = setting). {@code allowed} is the permissive value; for {@code details} it means details are shown.
 */
public record Choice(Kind kind, String subject, String scope, String name, boolean allowed, Instant actAt) {
    public enum Kind {
        CONSENT("identity.consent.recorded", "audience", "channel"),
        NOTIFICATION("identity.preference.recorded", "app", "setting");

        private final String eventType;
        private final String scopeField;
        private final String nameField;

        Kind(String eventType, String scopeField, String nameField) {
            this.eventType = eventType;
            this.scopeField = scopeField;
            this.nameField = nameField;
        }

        public String eventType() {
            return eventType;
        }

        public String code() {
            return name().toLowerCase(java.util.Locale.ROOT);
        }

        /**
         * Deterministic merge of every act. A restriction wins over an older permission, an equally old one and one
         * without a time. Consent starts off; a notification starts on.
         */
        public boolean resolve(Instant latestPermission, Instant latestRestriction) {
            if (latestRestriction == null) {
                return this == NOTIFICATION || latestPermission != null;
            }
            return latestPermission != null && latestPermission.isAfter(latestRestriction);
        }
    }

    public static final Set<String> CHANNELS = Set.of("push", "sms", "email");
    public static final Set<String> SETTINGS = Set.of("push", "orders", "reminders", "support", "details");

    public static Choice parse(Kind kind, JsonNode in, Instant sentAt) {
        String scope = Fields.oneOf(in, kind.scopeField,
                kind == Kind.CONSENT ? Fields.AUDIENCES : Fields.APPS);
        String name = Fields.oneOf(in, kind.nameField, kind == Kind.CONSENT ? CHANNELS : SETTINGS);
        return new Choice(kind, Fields.text(in, "subject", 128), scope, name, Fields.flag(in, "allowed"),
                Fields.optionalTime(in, "actAt", sentAt));
    }

    public static Choice of(Kind kind, String subject, String scope, String name, boolean allowed) {
        require(subject != null && scope != null && name != null);
        return new Choice(kind, subject, scope, name, allowed, null);
    }

    @Override
    public String toString() {
        return "Choice[" + kind + " " + scope + " " + name + "]";
    }
}
