package kz.zangar.identity.otp;

import jakarta.ws.rs.core.MultivaluedMap;
import jakarta.ws.rs.core.Response;
import java.time.Clock;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.jboss.logging.Logger;
import org.keycloak.authentication.AuthenticationFlowContext;
import org.keycloak.authentication.AuthenticationFlowError;
import org.keycloak.authentication.Authenticator;
import org.keycloak.events.Errors;
import org.keycloak.events.EventType;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.RealmModel;
import org.keycloak.models.UserModel;

/**
 * Passwordless phone sign-in inside the standard browser flow (Authorization Code + PKCE is unchanged).
 * Step 1 asks for the number, step 2 for the code. The response never reveals whether a number is registered: known and unknown
 * numbers get the same screens; in flows without self-registration an unknown/disabled number receives NO SMS (decoy record).
 * Accounts are matched ONLY by a previously VERIFIED phone attribute: an unverified number on any existing account never grants
 * access (no takeover by number collision). The number is not an identifier: new users get a random username.
 */
public class PhoneOtpAuthenticator implements Authenticator {
    private static final Logger LOG = Logger.getLogger(PhoneOtpAuthenticator.class);
    static final String NOTE_PHONE = "zangar.otp.phone";
    static final String ATTR_PHONE = "phone_number";
    static final String ATTR_VERIFIED = "phone_number_verified";

    @Override public void authenticate(AuthenticationFlowContext ctx) {
        ctx.challenge(ctx.getAuthenticationSession().getAuthNote(NOTE_PHONE) != null ? codeForm(ctx, null) : phoneForm(ctx, null));
    }

    @Override public void action(AuthenticationFlowContext ctx) {
        MultivaluedMap<String, String> f = ctx.getHttpRequest().getDecodedFormParameters();
        OtpConfig cfg = OtpConfig.from(ctx.getAuthenticatorConfig() == null ? null : ctx.getAuthenticatorConfig().getConfig());
        String pending = ctx.getAuthenticationSession().getAuthNote(NOTE_PHONE);
        if (f.containsKey("change")) {
            ctx.getAuthenticationSession().removeAuthNote(NOTE_PHONE);
            ctx.challenge(phoneForm(ctx, null));
        } else if (pending == null) {
            handlePhone(ctx, cfg, f.getFirst("phone"));
        } else if (f.containsKey("resend")) {
            send(ctx, cfg, pending, true);
        } else {
            handleCode(ctx, cfg, pending, f.getFirst("code"));
        }
    }

    private void handlePhone(AuthenticationFlowContext ctx, OtpConfig cfg, String raw) {
        String phone = PhoneNumbers.normalize(raw, cfg.defaultCountryCode());
        if (phone == null) {
            ctx.getEvent().error(Errors.INVALID_INPUT);
            ctx.failureChallenge(AuthenticationFlowError.INVALID_CREDENTIALS, phoneForm(ctx, "otpPhoneInvalid"));
            return;
        }
        send(ctx, cfg, phone, false);
    }

    private void send(AuthenticationFlowContext ctx, OtpConfig cfg, String phone, boolean resend) {
        KeycloakSession session = ctx.getSession();
        List<UserModel> owners = usersWithVerifiedPhone(session, ctx.getRealm(), phone);
        boolean deliver = owners.isEmpty() ? cfg.allowRegistration() : owners.size() == 1 && owners.get(0).isEnabled();
        OtpService svc = service(session);
        OtpService.SendResult r = svc.issue(phone, ctx.getConnection().getRemoteAddr(), cfg, deliver);
        switch (r) {
            case SENT, COOLDOWN -> {
                audit(ctx, r == OtpService.SendResult.COOLDOWN ? "otp_cooldown" : resend ? "otp_resent" : "otp_requested", phone);
                ctx.getAuthenticationSession().setAuthNote(NOTE_PHONE, phone);
                ctx.challenge(codeForm(ctx, r == OtpService.SendResult.COOLDOWN ? "otpCooldown" : null));
            }
            case RATE_LIMITED -> {
                audit(ctx, "otp_rate_limited", phone);
                ctx.getEvent().error(Errors.GENERIC_AUTHENTICATION_ERROR);
                ctx.getAuthenticationSession().removeAuthNote(NOTE_PHONE);
                ctx.failureChallenge(AuthenticationFlowError.INVALID_CREDENTIALS, phoneForm(ctx, "otpRateLimited"));
            }
            case DELIVERY_FAILED -> {
                audit(ctx, "otp_delivery_failed", phone);
                LOG.warn("sms delivery failed");   // no phone, no code
                ctx.getAuthenticationSession().removeAuthNote(NOTE_PHONE);
                ctx.failureChallenge(AuthenticationFlowError.INVALID_CREDENTIALS, phoneForm(ctx, "otpDeliveryFailed"));
            }
        }
    }

    private void handleCode(AuthenticationFlowContext ctx, OtpConfig cfg, String phone, String code) {
        OtpService.VerifyResult v = service(ctx.getSession()).verify(phone, code, cfg);
        audit(ctx, "otp_verify_" + v.name().toLowerCase(), phone);
        switch (v) {
            case OK -> {
                UserModel user = resolveUser(ctx, cfg, phone);
                if (user == null || !user.isEnabled()) {
                    ctx.getEvent().error(Errors.INVALID_USER_CREDENTIALS);
                    ctx.getAuthenticationSession().removeAuthNote(NOTE_PHONE);
                    ctx.failure(AuthenticationFlowError.INVALID_USER, ctx.form().setError("otpInvalid").createErrorPage(Response.Status.UNAUTHORIZED));
                    return;
                }
                ctx.getAuthenticationSession().removeAuthNote(NOTE_PHONE);
                ctx.setUser(user);
                ctx.success();
            }
            case INVALID -> {
                ctx.getEvent().error(Errors.INVALID_USER_CREDENTIALS);
                ctx.failureChallenge(AuthenticationFlowError.INVALID_CREDENTIALS, codeForm(ctx, "otpInvalid"));
            }
            case EXPIRED_OR_MISSING -> {
                ctx.getEvent().error(Errors.EXPIRED_CODE);
                ctx.failureChallenge(AuthenticationFlowError.EXPIRED_CODE, codeForm(ctx, "otpExpired"));
            }
            case TOO_MANY_ATTEMPTS -> {
                ctx.getEvent().error(Errors.INVALID_USER_CREDENTIALS);
                ctx.getAuthenticationSession().removeAuthNote(NOTE_PHONE);
                ctx.failureChallenge(AuthenticationFlowError.INVALID_CREDENTIALS, phoneForm(ctx, "otpTooMany"));
            }
        }
    }

    /** Existing verified owner, or (only when allowed) a new account created exactly once per number. */
    private UserModel resolveUser(AuthenticationFlowContext ctx, OtpConfig cfg, String phone) {
        KeycloakSession session = ctx.getSession();
        RealmModel realm = ctx.getRealm();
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
        ctx.getEvent().detail("registration", "phone");
        return created;
    }

    static List<UserModel> usersWithVerifiedPhone(KeycloakSession session, RealmModel realm, String phone) {
        return session.users().searchForUserByUserAttributeStream(realm, ATTR_PHONE, phone)
                .filter(u -> "true".equals(u.getFirstAttribute(ATTR_VERIFIED))).toList();
    }

    /**
     * Security audit trail through Keycloak's own event store (listener-agnostic, expires with eventsExpiration). Records WHAT happened and a
     * keyed pseudonymous reference to the number (HMAC with the server pepper, truncated) so repeated abuse of one number is traceable
     * without storing the number, the code or any token. Never pass secrets here.
     */
    private static void audit(AuthenticationFlowContext ctx, String what, String phone) {
        audit(ctx.getEvent(), what, phone);
    }

    static void audit(org.keycloak.events.EventBuilder base, String what, String phone) {
        try {
            base.clone().event(EventType.CUSTOM_REQUIRED_ACTION).detail("zangar_audit", what)
                    .detail("phone_ref", Settings.get().hasher.id(phone == null ? "none" : phone).substring(0, 12)).success();
        } catch (RuntimeException e) {
            LOG.warn("audit event could not be written");   // auditing must never break sign-in, and must not log the cause (could echo input)
        }
    }

    static OtpService service(KeycloakSession session) {
        Settings s = Settings.get();
        AtomicStore store = new KeycloakStore(session.singleUseObjects());
        SmsProvider resilient = new ResilientSmsProvider(new FakeSmsProvider(store, s.hasher), store, s.hasher::id, Clock.systemUTC(),
                ResilientSmsProvider.Policy.fromEnv(System::getenv), OtpMetrics.SMS, s.smsShared);
        return new OtpService(store, resilient, s.hasher, Clock.systemUTC(), s.testNumbers);
    }

    private Response phoneForm(AuthenticationFlowContext ctx, String error) {
        var form = ctx.form();
        if (error != null) form.setError(error);
        return form.createForm("phone-otp-phone.ftl");
    }

    private Response codeForm(AuthenticationFlowContext ctx, String message) {
        OtpConfig cfg = OtpConfig.from(ctx.getAuthenticatorConfig() == null ? null : ctx.getAuthenticatorConfig().getConfig());
        var form = ctx.form()
                .setAttribute("phoneMasked", PhoneNumbers.mask(ctx.getAuthenticationSession().getAuthNote(NOTE_PHONE)))
                .setAttribute("resendSeconds", cfg.resendCooldownSeconds())
                .setAttribute("codeLength", cfg.length());
        if (message != null) form.setError(message);
        return form.createForm("phone-otp-code.ftl");
    }

    @Override public boolean requiresUser() { return false; }
    @Override public boolean configuredFor(KeycloakSession s, RealmModel r, UserModel u) { return true; }
    @Override public void setRequiredActions(KeycloakSession s, RealmModel r, UserModel u) {}
    @Override public void close() {}
}
