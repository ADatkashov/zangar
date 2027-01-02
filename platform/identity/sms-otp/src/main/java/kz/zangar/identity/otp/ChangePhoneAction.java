package kz.zangar.identity.otp;

import jakarta.ws.rs.core.MultivaluedMap;
import java.util.List;
import org.jboss.logging.Logger;
import org.keycloak.authentication.InitiatedActionSupport;
import org.keycloak.authentication.RequiredActionContext;
import org.keycloak.authentication.RequiredActionProvider;
import org.keycloak.events.EventType;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.UserModel;
import org.keycloak.models.UserSessionModel;

/**
 * Safe phone change as a native Keycloak required action (usable as an application-initiated action: kc_action=ZANGAR_CHANGE_PHONE).
 * Keycloak itself provides what it already has: re-authentication (getMaxAuthAge), the action framework, the event store, session
 * revocation. Only what it lacks lives here: proving possession of the NEW number with a one-time code.
 * Rules: the new number is saved only after its code was verified; a number that already belongs to another account (or to this one)
 * is never revealed as such - the screens are identical and no SMS is sent (decoy), so the flow cannot be used to probe or to take over
 * an account; completion is serialized per number and re-checked, so two concurrent changes to one number cannot both win; the OLD
 * number is told about the change; every other session of the user is ended.
 */
public class ChangePhoneAction implements RequiredActionProvider {
    private static final Logger LOG = Logger.getLogger(ChangePhoneAction.class);
    static final String NOTE_NEW = "zangar.change.phone";

    @Override public InitiatedActionSupport initiatedActionSupport() { return InitiatedActionSupport.SUPPORTED; }
    @Override public void evaluateTriggers(RequiredActionContext ctx) {}
    @Override public int getMaxAuthAge(KeycloakSession session) { return 300; }   // Keycloak re-authenticates when the sign-in is older

    @Override public void requiredActionChallenge(RequiredActionContext ctx) {
        ctx.getAuthenticationSession().removeAuthNote(NOTE_NEW);
        ctx.challenge(ctx.form().createForm("phone-otp-phone.ftl"));
    }

    @Override public void processAction(RequiredActionContext ctx) {
        ClientIp.stamp(ctx.getEvent(), ctx.getSession());
        MultivaluedMap<String, String> f = ctx.getHttpRequest().getDecodedFormParameters();
        OtpConfig cfg = realmOtpConfig(ctx);
        String pending = ctx.getAuthenticationSession().getAuthNote(NOTE_NEW);
        if (f.containsKey("change")) {
            ctx.getAuthenticationSession().removeAuthNote(NOTE_NEW);
            ctx.challenge(ctx.form().createForm("phone-otp-phone.ftl"));
        } else if (pending == null) {
            request(ctx, cfg, f.getFirst("phone"));
        } else if (f.containsKey("resend")) {
            send(ctx, cfg, pending);
        } else {
            verify(ctx, cfg, pending, f.getFirst("code"));
        }
    }

    /** One OTP policy for the realm: the configuration of the phone-OTP step of the browser flows (limits, TTL, cooldown, length). */
    static OtpConfig realmOtpConfig(RequiredActionContext ctx) {
        var realm = ctx.getRealm();
        return OtpConfig.from(realm.getAuthenticationFlowsStream()
                .flatMap(f -> realm.getAuthenticationExecutionsStream(f.getId()))
                .filter(e -> PhoneOtpAuthenticatorFactory.ID.equals(e.getAuthenticator()) && e.getAuthenticatorConfig() != null)
                .map(e -> realm.getAuthenticatorConfigById(e.getAuthenticatorConfig()))
                .filter(java.util.Objects::nonNull)
                .map(c -> c.getConfig())
                .findFirst().orElse(null));
    }

    private void request(RequiredActionContext ctx, OtpConfig cfg, String raw) {
        String phone = PhoneNumbers.normalize(raw, cfg.defaultCountryCode());
        if (phone == null) {
            ctx.challenge(ctx.form().setError("otpPhoneInvalid").createForm("phone-otp-phone.ftl"));
            return;
        }
        send(ctx, cfg, phone);
    }

    private void send(RequiredActionContext ctx, OtpConfig cfg, String phone) {
        KeycloakSession session = ctx.getSession();
        UserModel user = ctx.getUser();
        boolean free = PhoneAccounts.usersWithVerifiedPhone(session, ctx.getRealm(), phone).isEmpty();
        boolean deliver = free && !phone.equals(user.getFirstAttribute(PhoneAccounts.ATTR_PHONE));
        OtpService.SendResult r = PhoneOtpAuthenticator.service(session).issue(phone, ClientIp.of(session), cfg, deliver,
                SmsLanguages.resolve(session, ctx.getRealm(), user, null));
        switch (r) {
            case SENT, COOLDOWN -> {
                PhoneOtpAuthenticator.audit(ctx.getEvent(), "phone_change_requested", phone);
                ctx.getAuthenticationSession().setAuthNote(NOTE_NEW, phone);
                ctx.challenge(codeForm(ctx, cfg, r == OtpService.SendResult.COOLDOWN ? "otpCooldown" : null));
            }
            case RATE_LIMITED -> {
                PhoneOtpAuthenticator.audit(ctx.getEvent(), "phone_change_rate_limited", phone);
                ctx.challenge(ctx.form().setError("otpRateLimited").createForm("phone-otp-phone.ftl"));
            }
            case DELIVERY_FAILED -> {
                PhoneOtpAuthenticator.audit(ctx.getEvent(), "phone_change_delivery_failed", phone);
                ctx.challenge(ctx.form().setError("otpDeliveryFailed").createForm("phone-otp-phone.ftl"));
            }
        }
    }

    private void verify(RequiredActionContext ctx, OtpConfig cfg, String phone, String code) {
        KeycloakSession session = ctx.getSession();
        OtpService.VerifyResult v = PhoneOtpAuthenticator.service(session).verify(phone, code, cfg);
        PhoneOtpAuthenticator.audit(ctx.getEvent(), "phone_change_verify_" + v.name().toLowerCase(), phone);
        switch (v) {
            case OK -> complete(ctx, phone);
            case INVALID -> ctx.challenge(codeForm(ctx, cfg, "otpInvalid"));
            case EXPIRED_OR_MISSING -> ctx.challenge(codeForm(ctx, cfg, "otpExpired"));
            case TOO_MANY_ATTEMPTS -> {
                ctx.getAuthenticationSession().removeAuthNote(NOTE_NEW);
                ctx.challenge(ctx.form().setError("otpTooMany").createForm("phone-otp-phone.ftl"));
            }
        }
    }

    private void complete(RequiredActionContext ctx, String phone) {
        KeycloakSession session = ctx.getSession();
        UserModel user = ctx.getUser();
        String lock = "phone-change:" + Settings.get().hasher.id(phone);
        boolean owned = session.singleUseObjects().putIfAbsent(lock, 30);
        boolean taken = PhoneAccounts.usersWithVerifiedPhone(session, ctx.getRealm(), phone).stream().anyMatch(u -> !u.getId().equals(user.getId()));
        if (!owned || taken) {   // lost a race, or the number became another account's meanwhile: change nothing, say nothing specific
            PhoneOtpAuthenticator.audit(ctx.getEvent(), "phone_change_refused", phone);
            ctx.getAuthenticationSession().removeAuthNote(NOTE_NEW);
            ctx.challenge(ctx.form().setError("otpInvalid").createForm("phone-otp-phone.ftl"));
            return;
        }
        String old = user.getFirstAttribute(PhoneAccounts.ATTR_PHONE);
        user.setSingleAttribute(PhoneAccounts.ATTR_PHONE, phone);
        user.setSingleAttribute(PhoneAccounts.ATTR_VERIFIED, "true");
        if (PhoneAccounts.usersWithVerifiedPhone(session, ctx.getRealm(), phone).size() > 1) {   // a concurrent writer won: put the old number back
            if (old != null) user.setSingleAttribute(PhoneAccounts.ATTR_PHONE, old); else user.removeAttribute(PhoneAccounts.ATTR_PHONE);
            PhoneOtpAuthenticator.audit(ctx.getEvent(), "phone_change_refused", phone);
            ctx.getAuthenticationSession().removeAuthNote(NOTE_NEW);
            ctx.challenge(ctx.form().setError("otpInvalid").createForm("phone-otp-phone.ftl"));
            return;
        }
        // The session that is performing the change stays: the SSO cookie identifies it (an application-initiated action runs in a
        // separate authentication session); during a fresh sign-in the user session id equals the root authentication session id.
        var sso = org.keycloak.services.managers.AuthenticationManager.authenticateIdentityCookie(session, ctx.getRealm(), true);
        String current = sso != null && sso.getSession() != null ? sso.getSession().getId() : ctx.getAuthenticationSession().getParentSession().getId();
        List<UserSessionModel> others = session.sessions().getUserSessionsStream(ctx.getRealm(), user).filter(s -> !s.getId().equals(current)).toList();
        others.forEach(s -> session.sessions().removeUserSession(ctx.getRealm(), s));   // refresh tokens of ended sessions stop working
        PhoneOtpAuthenticator.audit(ctx.getEvent(), "phone_change_completed", phone);
        ctx.getEvent().clone().event(EventType.UPDATE_PROFILE).detail("zangar_audit", "phone_changed")
                .detail("sessions_ended", Integer.toString(others.size())).success();
        ctx.getAuthenticationSession().removeAuthNote(NOTE_NEW);
        if (old != null && !old.equals(phone)) {
            try {
                PhoneOtpAuthenticator.service(session).provider().send(old,
                        OtpMessages.phoneChanged(SmsLanguages.resolve(session, ctx.getRealm(), user, null)));   // best effort: the change itself is already safe
            } catch (SmsProvider.SmsException e) {
                LOG.warn("notice to the previous number could not be delivered");
            }
        }
        ctx.success();
    }

    private jakarta.ws.rs.core.Response codeForm(RequiredActionContext ctx, OtpConfig cfg, String message) {
        var form = ctx.form()
                .setAttribute("phoneMasked", PhoneNumbers.mask(ctx.getAuthenticationSession().getAuthNote(NOTE_NEW)))
                .setAttribute("resendSeconds", cfg.resendCooldownSeconds())
                .setAttribute("codeLength", cfg.length());
        if (message != null) form.setError(message);
        return form.createForm("phone-otp-code.ftl");
    }

    @Override public void close() {}
}
