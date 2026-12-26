package kz.zangar.identity.otp;

import java.util.List;
import java.util.Locale;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.RealmModel;
import org.keycloak.models.UserModel;

/**
 * Picks the SMS language from what Keycloak already knows. Keycloak's own locale resolution covers the browser flow
 * ({@code kc_locale}, the user's profile locale, the locale cookie, {@code ui_locales}, {@code Accept-Language}, realm default);
 * the native endpoint has no authentication session, so it passes the request's {@code ui_locales} explicitly.
 */
final class SmsLanguages {
    private SmsLanguages() {}

    /** For sign-in: the profile locale counts only when the number belongs to exactly one account. */
    static OtpMessages.Language resolve(KeycloakSession session, RealmModel realm, String phone, String uiLocales) {
        List<UserModel> owners = PhoneAccounts.usersWithVerifiedPhone(session, realm, phone);
        return resolve(session, realm, owners.size() == 1 ? owners.get(0) : null, uiLocales);
    }

    static OtpMessages.Language resolve(KeycloakSession session, RealmModel realm, UserModel user, String uiLocales) {
        Locale resolved = session.getContext().resolveLocale(user);
        return OtpMessages.choose(uiLocales, resolved == null ? null : resolved.getLanguage(), realm.getDefaultLocale());
    }
}
