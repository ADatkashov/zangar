package com.zangar.platformcore.identity.application;

import com.zangar.platformcore.identity.domain.Choice;
import com.zangar.platformcore.identity.infrastructure.ChoiceStore;
import com.zangar.platformcore.identity.infrastructure.PublishedState;
import com.zangar.platformcore.identity.infrastructure.RecordStore;
import java.util.List;
import java.util.Map;
import tools.jackson.databind.node.JsonNodeFactory;
import tools.jackson.databind.node.ObjectNode;

/** Turns the stored records and acts into the published, merged state. */
public class Projector {
    private static final Map<String, String> APP_OF_AUDIENCE =
            Map.of("CLIENT", "client", "PRO", "pro", "BUSINESS", "business");

    private final RecordStore records;
    private final ChoiceStore choices;
    private final PublishedState published;

    public Projector(RecordStore records, ChoiceStore choices, PublishedState published) {
        this.records = records;
        this.choices = choices;
        this.published = published;
    }

    /** Profile, operator roles per domain, notification settings per app and marketing permissions per audience. */
    public void account(String subject) {
        ObjectNode state = JsonNodeFactory.instance.objectNode();
        records.profile(subject).ifPresent(profile -> state.set("profile", profile));
        records.operatorRoles(subject).forEach((domain, role) -> state.withObjectProperty("operatorRoles")
                .set(domain, role));
        permissions(state, choices.effective(subject));
        records.deliveryPrefs(subject).forEach(pref -> state.withObjectProperty("marketing")
                .withObjectProperty(pref.get("audience").asString()).set("delivery", pref));
        published.publish("account", subject, state);
    }

    private void permissions(ObjectNode state, List<ChoiceStore.Effective> effective) {
        for (ChoiceStore.Effective choice : effective) {
            if (choice.kind() == Choice.Kind.NOTIFICATION) {
                state.withObjectProperty("notifications").withObjectProperty(choice.scope())
                        .put(choice.name(), choice.allowed());
            } else {
                // Switching push off also stops marketing push, whatever the consent says.
                boolean allowed = choice.allowed() && (!choice.name().equals("push")
                        || pushEnabled(effective, APP_OF_AUDIENCE.get(choice.scope())));
                state.withObjectProperty("marketing").withObjectProperty(choice.scope())
                        .put(choice.name(), allowed);
            }
        }
    }

    private static boolean pushEnabled(List<ChoiceStore.Effective> effective, String app) {
        return effective.stream().noneMatch(c -> c.kind() == Choice.Kind.NOTIFICATION && c.scope().equals(app)
                && c.name().equals("push") && !c.allowed());
    }

    /** Ids are unique only inside their domain. */
    public void address(String source, String id) {
        records.address(source, id).ifPresentOrElse(
                stored -> published.publish("address", source + ":" + id, stored.payload()),
                () -> published.remove("address", source + ":" + id));
    }

    public void device(String id) {
        records.device(id).ifPresentOrElse(stored -> published.publish("device", id, stored.payload()),
                () -> published.remove("device", id));
    }

    public void erased(String subject) {
        published.eraseAccount(subject);
    }
}
