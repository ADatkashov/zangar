package com.zangar.beauty.global.application;

import com.zangar.beauty.global.infrastructure.GlobalRows;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.globaldata.producer.Outbox;
import tools.jackson.databind.node.ArrayNode;
import tools.jackson.databind.node.JsonNodeFactory;
import tools.jackson.databind.node.ObjectNode;

/** The wire form of this service's rows (platform-core README, identity and companies contracts). */
final class GlobalPayloads {
    private GlobalPayloads() { }

    static ObjectNode operator(GlobalRows.Operator row) {
        return object().put("subject", row.subject()).put("changedAt", row.changedAt().toString())
                .put("displayName", row.displayName().strip()).put("role", row.role()).put("active", row.active());
    }

    static ObjectNode device(GlobalRows.Device row) {
        return object().put("subject", row.subject()).put("changedAt", row.changedAt().toString())
                .put("app", row.app()).put("installationId", row.installationId().toString())
                .put("token", row.token()).put("platform", row.platform()).put("locale", row.locale());
    }

    static String deviceKey(String app, java.util.UUID installationId) {
        return app + ":" + installationId;
    }

    static Outbox.Change preference(GlobalRows.Preference row) {
        ObjectNode payload = object().put("subject", row.subject()).put("app", row.app()).put("setting", "push")
                .put("allowed", row.pushEnabled()).put("actAt", row.changedAt().toString());
        return Outbox.Change.of("identity.preference.recorded", "preference",
                row.subject() + ":" + row.app() + ":push", payload);
    }

    static Outbox.Change partner(GlobalRows.Partner row) {
        ObjectNode payload = object().put("name", row.name()).put("citySlug", row.city()).put("active", row.active());
        ArrayNode members = payload.putArray("members");
        row.members().forEach(members::add);
        return new Outbox.Change("companies.profile.changed", 1, "company_profile", row.id().toString(),
                CityIds.of(row.city()), false, payload);
    }

    private static ObjectNode object() {
        return JsonNodeFactory.instance.objectNode();
    }
}
