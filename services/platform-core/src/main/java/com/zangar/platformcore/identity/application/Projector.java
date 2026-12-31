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
    /** The reading domains, in stream name order. */
    public static final List<String> DOMAINS = List.of("beauty", "home");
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

    /**
     * What one domain needs about a person. A domain with a relationship gets the profile, its own operator role and the
     * merged settings. Any other domain gets only restrictions (withdrawals, opt-outs, message limits), so that it can
     * never act on a permission that was taken back, and nothing that identifies more than the account id.
     */
    public void account(String subject) {
        var profile = records.profile(subject);
        var roles = records.operatorRoles(subject);
        var effective = choices.effective(subject);
        var prefs = records.deliveryPrefs(subject);
        for (String domain : DOMAINS) {
            boolean related = records.relates(domain, subject);
            ObjectNode state = JsonNodeFactory.instance.objectNode();
            if (related) {
                profile.ifPresent(stored -> {
                    ObjectNode copy = stored.payload().deepCopy();
                    // A storage key means something only in the domain that stored the file.
                    if (!stored.id().equals(domain)) {
                        copy.remove("avatarKey");
                    }
                    state.set("profile", copy);
                });
                if (roles.containsKey(domain)) {
                    state.withObjectProperty("operatorRoles").set(domain, roles.get(domain));
                }
            }
            permissions(state, effective, related);
            prefs.forEach(pref -> state.withObjectProperty("marketing")
                    .withObjectProperty(pref.get("audience").asString()).set("delivery", pref));
            // Never a tombstone here: that would tell the domain to erase the person.
            if (related || !state.isEmpty() || published.published(domain, "account", subject)) {
                published.publish(domain, "account", subject, state);
            }
        }
    }

    private void permissions(ObjectNode state, List<ChoiceStore.Effective> effective, boolean related) {
        for (ChoiceStore.Effective choice : effective) {
            boolean notification = choice.kind() == Choice.Kind.NOTIFICATION;
            // Switching push off also stops marketing push, whatever the consent says.
            boolean allowed = choice.allowed() && (notification || !choice.name().equals("push")
                    || pushEnabled(effective, APP_OF_AUDIENCE.get(choice.scope())));
            if (related || !allowed) {
                state.withObjectProperty(notification ? "notifications" : "marketing")
                        .withObjectProperty(choice.scope()).put(choice.name(), allowed);
            }
        }
    }

    private static boolean pushEnabled(List<ChoiceStore.Effective> effective, String app) {
        return effective.stream().noneMatch(c -> c.kind() == Choice.Kind.NOTIFICATION && c.scope().equals(app)
                && c.name().equals("push") && !c.allowed());
    }

    /** An address goes back only to the domain it came from; ids are unique only inside their domain. */
    public void address(String source, String id) {
        records.address(source, id).ifPresentOrElse(
                stored -> published.publish(source, "address", source + ":" + id, stored.payload()),
                () -> published.remove(source, "address", source + ":" + id));
    }

    /** A domain gets the winning registration only for a person it registered that installation for. */
    public void device(String id) {
        var winner = records.device(id);
        for (String domain : DOMAINS) {
            if (winner.isPresent() && records.registered(domain, id, winner.get().subject())) {
                published.publish(domain, "device", id, winner.get().payload());
            } else {
                published.remove(domain, "device", id);
            }
        }
    }

    /** Every domain has to answer a pending deletion, so every domain learns of it, and of nothing more. */
    public void erasurePending(String subject) {
        ObjectNode state = JsonNodeFactory.instance.objectNode().put("subject", subject).put("state", "PENDING");
        DOMAINS.forEach(domain -> published.publish(domain, "erasure", subject, state));
    }

    public void erased(String subject) {
        for (String domain : DOMAINS) {
            published.eraseAccount(domain, subject);
            published.remove(domain, "erasure", subject);
        }
    }
}
