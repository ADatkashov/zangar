package kz.zangar.identity.otp;

import java.util.List;
import java.util.UUID;
import org.jboss.logging.Logger;
import org.keycloak.events.EventBuilder;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.RealmModel;
import org.keycloak.models.UserModel;

/**
 * Account rules shared by EVERY phone sign-in path (browser authenticator and native endpoint), so the two can never diverge:
 * a number matches only a previously VERIFIED phone attribute; a new account is created exactly once per number and only when the
 * flow allows self-registration; several accounts sharing one verified number are refused.
 */
final class PhoneAccounts {
    private static final Logger LOG = Logger.getLogger(PhoneAccounts.class);
    static final String ATTR_PHONE = "phone_number";
    static final String ATTR_VERIFIED = "phone_number_verified";

    private PhoneAccounts() {}

    static List<UserModel> usersWithVerifiedPhone(KeycloakSession session, RealmModel realm, String phone) {
        return session.users().searchForUserByUserAttributeStream(realm, ATTR_PHONE, phone)
                .filter(u -> "true".equals(u.getFirstAttribute(ATTR_VERIFIED))).toList();
    }

    /** Whether an SMS must really be sent: existing enabled single owner, or an unknown number in a flow that registers. */
    static boolean shouldDeliver(KeycloakSession session, RealmModel realm, OtpConfig cfg, String phone) {
        List<UserModel> owners = usersWithVerifiedPhone(session, realm, phone);
        return owners.isEmpty() ? cfg.allowRegistration() : owners.size() == 1 && owners.get(0).isEnabled();
    }

    /** Existing verified owner, or (only when allowed) a new account created exactly once per number. Null = refuse. */
    static UserModel resolveOrCreate(KeycloakSession session, RealmModel realm, OtpConfig cfg, String phone, EventBuilder event) {
        List<UserModel> owners = usersWithVerifiedPhone(session, realm, phone);
        if (owners.size() == 1) return owners.get(0);
        if (owners.size() > 1) {
            LOG.error("data integrity: several accounts share one verified phone; refusing sign-in");
            return null;
        }
        if (!cfg.allowRegistration()) return null;
        String lock = "phone-create:" + Settings.get().hasher.id(phone);
        if (!session.singleUseObjects().putIfAbsent(lock, 30)) return null;   // a concurrent registration of the same number is in flight
        UserModel created = session.users().addUser(realm, "u-" + UUID.randomUUID());
        created.setEnabled(true);
        created.setSingleAttribute(ATTR_PHONE, phone);
        created.setSingleAttribute(ATTR_VERIFIED, "true");
        if (usersWithVerifiedPhone(session, realm, phone).size() > 1) {   // lost a race: keep exactly one account
            session.users().removeUser(realm, created);
            return null;
        }
        event.detail("registration", "phone");
        return created;
    }
}
