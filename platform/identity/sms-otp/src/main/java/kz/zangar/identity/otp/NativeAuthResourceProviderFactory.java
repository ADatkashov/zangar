package kz.zangar.identity.otp;

import jakarta.ws.rs.Consumes;
import jakarta.ws.rs.NotFoundException;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import java.net.URI;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import org.jboss.logging.Logger;
import org.keycloak.Config;
import org.keycloak.OAuth2Constants;
import org.keycloak.authentication.AuthenticationProcessor;
import org.keycloak.common.util.Time;
import org.keycloak.events.EventBuilder;
import org.keycloak.events.EventType;
import org.keycloak.models.ClientModel;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.KeycloakSessionFactory;
import org.keycloak.models.RealmModel;
import org.keycloak.models.UserModel;
import org.keycloak.models.UserSessionModel;
import org.keycloak.protocol.LoginProtocol;
import org.keycloak.protocol.oidc.OIDCLoginProtocol;
import org.keycloak.protocol.oidc.utils.RedirectUtils;
import org.keycloak.services.Urls;
import org.keycloak.services.managers.AuthenticationManager;
import org.keycloak.services.managers.AuthenticationSessionManager;
import org.keycloak.services.resource.RealmResourceProvider;
import org.keycloak.services.resource.RealmResourceProviderFactory;
import org.keycloak.sessions.AuthenticationSessionModel;

/**
 * Native (in-app) phone sign-in for the consumer app (ADR-009). Two public endpoints:
 *   POST /realms/{realm}/zangar-native-auth/otp/request  {client_id, redirect_uri, phone, code_challenge, state, nonce, scope, ui_locales?}
 *   POST /realms/{realm}/zangar-native-auth/otp/verify   {txn, code}
 * Every one-time-code rule is the SAME code as the browser flow (OtpService + the flow's own OtpConfig): code lifetime, single use,
 * attempt limit, resend cooldown, per-phone and per-IP send limits, uniform answers for unknown numbers, account rules
 * (PhoneAccounts). A successful verification returns a STANDARD authorization code bound to the app's PKCE challenge; the app then
 * uses the normal token endpoint, so tokens, roles, audiences, refresh rotation and logout are the browser flow's.
 *
 * Gates (all answer 404, revealing nothing): ZANGAR_NATIVE_OTP=1 AND the client attribute zangar.native.otp=true AND a public
 * code-flow client AND a phone-OTP step in the client's browser flow. Fail closed: if the user still has any required action or
 * consent to do, no code is issued and the answer is "use_browser". No browser cookie is created or returned.
 */
public class NativeAuthResourceProviderFactory implements RealmResourceProviderFactory {
    public static final String CLIENT_ATTRIBUTE = "zangar.native.otp";
    /** Platform role the account must hold for this client (the native counterpart of the browser flow's role gate). Absent = no gate (consumer). */
    public static final String ROLE_ATTRIBUTE = "zangar.required.role";

    @Override public String getId() { return "zangar-native-auth"; }

    @Override public RealmResourceProvider create(KeycloakSession session) {
        return new RealmResourceProvider() {
            @Override public Object getResource() { return new Resource(session); }
            @Override public void close() {}
        };
    }

    @Override public void init(Config.Scope config) {}
    @Override public void postInit(KeycloakSessionFactory factory) {}
    @Override public void close() {}

    public static class Resource {
        private static final Logger LOG = Logger.getLogger(Resource.class);
        private final KeycloakSession session;

        Resource(KeycloakSession session) { this.session = session; }

        private record Gate(RealmModel realm, ClientModel client, OtpConfig cfg) {}

        /** Everything that must hold before any work is done. Anything else is a plain 404. */
        private Gate gate(String clientId) {
            if (!Settings.get().nativeOtp) throw new NotFoundException();
            RealmModel realm = session.getContext().getRealm();
            ClientModel client = clientId == null ? null : realm.getClientByClientId(clientId);
            if (client == null || !client.isEnabled() || !client.isPublicClient() || !client.isStandardFlowEnabled()
                    || client.isDirectAccessGrantsEnabled() || !"true".equals(client.getAttribute(CLIENT_ATTRIBUTE))) {
                throw new NotFoundException();
            }
            OtpConfig cfg = FlowOtpConfig.resolve(realm, client);
            if (cfg == null) throw new NotFoundException();
            return new Gate(realm, client, cfg);
        }

        @POST @Path("otp/request") @Consumes(MediaType.APPLICATION_JSON) @Produces(MediaType.APPLICATION_JSON)
        public Response request(Map<String, String> in) {
            Gate g = gate(in == null ? null : in.get("client_id"));
            String redirect = in.get("redirect_uri");
            String challenge = in.get("code_challenge");
            if (redirect == null || redirect.length() > 512 || RedirectUtils.verifyRedirectUri(session, redirect, g.client()) == null) return err(400, "invalid_request");
            if (challenge == null || !NativeTransactions.CHALLENGE.matcher(challenge).matches()) return err(400, "invalid_request");
            if (!NativeTransactions.boundedOrNull(in.get("state")) || !NativeTransactions.boundedOrNull(in.get("nonce")) || !NativeTransactions.boundedOrNull(in.get("scope"))) return err(400, "invalid_request");
            String phone = PhoneNumbers.normalize(in.get("phone"), g.cfg().defaultCountryCode());
            if (phone == null) return err(400, "invalid_phone");

            EventBuilder base = events(g);
            boolean deliver = PhoneAccounts.shouldDeliver(session, g.realm(), g.cfg(), phone);
            OtpService.SendResult r = PhoneOtpAuthenticator.service(session).issue(phone, ClientIp.of(session), g.cfg(), deliver,
                    SmsLanguages.resolve(session, g.realm(), phone, in.get("ui_locales")));
            switch (r) {
                case SENT, COOLDOWN -> {
                    PhoneOtpAuthenticator.audit(base, r == OtpService.SendResult.COOLDOWN ? "native_otp_cooldown" : "native_otp_requested", phone);
                    String txn = transactions().create(new NativeTransactions.Txn(phone, g.client().getClientId(), redirect, challenge,
                            in.get("state"), in.get("nonce"), in.getOrDefault("scope", "openid")), g.cfg().ttlSeconds());
                    Map<String, Object> out = new LinkedHashMap<>();
                    out.put("txn", txn);
                    out.put("code_length", g.cfg().length());
                    out.put("expires_in", g.cfg().ttlSeconds());
                    out.put("resend_after", g.cfg().resendCooldownSeconds());
                    if (r == OtpService.SendResult.COOLDOWN) out.put("notice", "cooldown");
                    return ok(out);
                }
                case RATE_LIMITED -> {
                    PhoneOtpAuthenticator.audit(base, "native_otp_rate_limited", phone);
                    return err(429, "rate_limited");
                }
                default -> {
                    PhoneOtpAuthenticator.audit(base, "native_otp_delivery_failed", phone);
                    LOG.warn("native sms delivery failed");   // no phone, no code
                    return err(503, "delivery_failed");
                }
            }
        }

        @POST @Path("otp/verify") @Consumes(MediaType.APPLICATION_JSON) @Produces(MediaType.APPLICATION_JSON)
        public Response verify(Map<String, String> in) {
            if (!Settings.get().nativeOtp) throw new NotFoundException();
            NativeTransactions tx = transactions();
            String id = in == null ? null : in.get("txn");
            NativeTransactions.Txn t = tx.get(id);
            if (t == null) return err(410, "expired");
            Gate g = gate(t.clientId());   // re-checked: the client may have been changed since the request
            EventBuilder base = events(g);
            OtpService.VerifyResult v = PhoneOtpAuthenticator.service(session).verify(t.phone(), in.get("code"), g.cfg());
            PhoneOtpAuthenticator.audit(base, "native_otp_verify_" + v.name().toLowerCase(), t.phone());
            switch (v) {
                case INVALID -> { return err(401, "invalid"); }
                case EXPIRED_OR_MISSING -> { tx.end(id); return err(410, "expired"); }
                case TOO_MANY_ATTEMPTS -> { tx.end(id); return err(429, "too_many_attempts"); }
                default -> { /* OK: fall through to account resolution */ }
            }
            tx.end(id);   // single use: the attempt is over whatever happens next
            UserModel user = PhoneAccounts.resolveOrCreate(session, g.realm(), g.cfg(), t.phone(), base);
            if (user == null || !user.isEnabled() || !holdsRequiredRole(g, user)) return err(401, "invalid");   // same answer as a wrong code: no account oracle
            return issueCode(g, t, user, base);
        }

        /**
         * Same steps as AuthenticationManager.finishedRequiredActions WITHOUT redirectAfterSuccessfulFlow, which would write the browser SSO
         * cookies a native app must never receive. Required actions / consent pending => no code, the app must use the browser.
         */
        private Response issueCode(Gate g, NativeTransactions.Txn t, UserModel user, EventBuilder base) {
            RealmModel realm = g.realm();
            ClientModel client = g.client();
            var root = new AuthenticationSessionManager(session).createAuthenticationSession(realm, false);   // no browser cookie
            AuthenticationSessionModel as = root.createAuthenticationSession(client);
            as.setProtocol(OIDCLoginProtocol.LOGIN_PROTOCOL);
            as.setRedirectUri(t.redirectUri());
            as.setAction(AuthenticationSessionModel.Action.AUTHENTICATE.name());
            as.setClientNote(OIDCLoginProtocol.RESPONSE_TYPE_PARAM, "code");
            as.setClientNote(OIDCLoginProtocol.REDIRECT_URI_PARAM, t.redirectUri());
            as.setClientNote(OIDCLoginProtocol.ISSUER, Urls.realmIssuer(session.getContext().getUri().getBaseUri(), realm.getName()));
            as.setClientNote(OIDCLoginProtocol.CODE_CHALLENGE_PARAM, t.codeChallenge());
            as.setClientNote(OIDCLoginProtocol.CODE_CHALLENGE_METHOD_PARAM, "S256");
            if (!t.state().isEmpty()) as.setClientNote(OIDCLoginProtocol.STATE_PARAM, t.state());
            if (!t.nonce().isEmpty()) as.setClientNote(OIDCLoginProtocol.NONCE_PARAM, t.nonce());
            as.setClientNote(OAuth2Constants.SCOPE, t.scope().isEmpty() ? "openid" : t.scope());
            as.setAuthenticatedUser(user);
            session.getContext().setClient(client);
            session.getContext().setAuthenticationSession(as);

            var connection = session.getContext().getConnection();
            var request = session.getContext().getHttpRequest();
            EventBuilder event = ClientIp.stamp(new EventBuilder(realm, session, connection), session).event(EventType.LOGIN).client(client).detail("zangar_native", "otp");
            String pending = AuthenticationManager.nextRequiredAction(session, as, request, event);
            if (pending != null) {
                LOG.infof("native sign-in: no code (%s pending), the app must use the browser", pending);
                new AuthenticationSessionManager(session).removeAuthenticationSession(realm, as, true);
                return err(409, "use_browser");
            }
            var ctx = AuthenticationProcessor.attachSession(as, null, session, realm, connection, event);
            UserSessionModel us = ctx.getClientSession().getUserSession();
            us.setState(UserSessionModel.State.LOGGED_IN);
            us.setNote(AuthenticationManager.AUTH_TIME, String.valueOf(Time.currentTime()));
            AuthenticationManager.logSuccess(session, as);
            event.session(us);
            LoginProtocol protocol = session.getProvider(LoginProtocol.class, as.getProtocol());
            protocol.setRealm(realm).setHttpHeaders(request.getHttpHeaders()).setUriInfo(session.getContext().getUri()).setEventBuilder(event);
            Response response = protocol.authenticated(as, us, ctx);
            event.success();
            URI location = response != null && response.getStatus() == 302 ? response.getLocation() : null;
            if (location == null || !location.toString().startsWith(t.redirectUri())) {
                LOG.warn("native sign-in: unexpected protocol response, no code returned");
                return err(409, "use_browser");
            }
            Map<String, Object> out = new LinkedHashMap<>();
            for (String kv : location.getRawQuery() == null ? new String[0] : location.getRawQuery().split("&")) {
                int i = kv.indexOf('=');
                if (i > 0) out.put(kv.substring(0, i), URLDecoder.decode(kv.substring(i + 1), StandardCharsets.UTF_8));
            }
            out.keySet().retainAll(Set.of("code", "state", "iss", "session_state"));
            return ok(out);
        }

        /** Mirrors the browser flow's "conditional-user-role + deny" gate, which the native path never runs. */
        private static boolean holdsRequiredRole(Gate g, UserModel user) {
            // A verified applicant may receive a Business-client token without the business role.
            // Home Services still checks its own activated membership before granting partner access.
            if ("zangar-business".equals(g.client().getClientId()) && g.cfg().allowRegistration()
                    && "true".equals(g.client().getAttribute("zangar.business.enrollment"))) return true;
            String name = g.client().getAttribute(ROLE_ATTRIBUTE);
            if (name == null || name.isBlank()) return true;
            var role = g.realm().getRole(name.strip());
            return role != null && user.hasRole(role);
        }

        private NativeTransactions transactions() {
            return new NativeTransactions(new KeycloakStore(session.singleUseObjects()), Settings.get().hasher);
        }

        private EventBuilder events(Gate g) {
            return ClientIp.stamp(new EventBuilder(g.realm(), session, session.getContext().getConnection()), session).client(g.client());
        }

        private static Response ok(Map<String, Object> body) {
            return Response.ok(body).header("Cache-Control", "no-store").header("Pragma", "no-cache").build();
        }

        private static Response err(int status, String code) {
            return Response.status(status).entity(Map.of("error", code)).header("Cache-Control", "no-store").header("Pragma", "no-cache").build();
        }
    }
}
