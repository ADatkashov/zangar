package com.zangar.beauty.partner.domain;

import java.util.UUID;

/** The linked profile plus the state of the {@code pro} role; after "granted" the app must obtain a new token. */
public record InviteAcceptance(
        UUID id, String name, String photoUrl, UUID partnerId, String partnerName, String city,
        boolean active, boolean available, boolean verified, boolean restricted, String proRole) {
    public static InviteAcceptance of(MeView me, String proRole) {
        return new InviteAcceptance(me.id(), me.name(), me.photoUrl(), me.partnerId(), me.partnerName(), me.city(),
                me.active(), me.available(), me.verified(), me.restricted(), proRole);
    }
}
