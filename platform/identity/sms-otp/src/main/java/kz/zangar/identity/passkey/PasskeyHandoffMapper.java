package kz.zangar.identity.passkey;

import java.util.HashMap;
import java.util.List;
import org.keycloak.models.ClientSessionContext;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.ProtocolMapperModel;
import org.keycloak.models.UserSessionModel;
import org.keycloak.protocol.oidc.mappers.AbstractOIDCProtocolMapper;
import org.keycloak.protocol.oidc.mappers.OIDCAccessTokenMapper;
import org.keycloak.protocol.oidc.mappers.TokenIntrospectionTokenMapper;
import org.keycloak.provider.ProviderConfigProperty;
import org.keycloak.representations.AccessToken;

/**
 * Tokens of a passkey-registration handoff session carry no roles and no audience, so no resource server accepts them: a
 * one-time ticket can never be turned into API access or a second working session. Runs after every other mapper. The
 * {@code zangar_handoff} claim tells the app which browser session to end.
 */
public class PasskeyHandoffMapper extends AbstractOIDCProtocolMapper implements OIDCAccessTokenMapper, TokenIntrospectionTokenMapper {
    public static final String ID = "zangar-passkey-handoff-mapper";
    static final String CLAIM = "zangar_handoff";

    @Override public String getId() { return ID; }
    @Override public String getDisplayType() { return "ZANGAR passkey handoff restriction"; }
    @Override public String getDisplayCategory() { return TOKEN_MAPPER_CATEGORY; }
    @Override public String getHelpText() { return "Removes roles and audience from tokens of a passkey handoff session."; }
    @Override public List<ProviderConfigProperty> getConfigProperties() { return List.of(); }
    @Override public int getPriority() { return 1000; }

    @Override public AccessToken transformAccessToken(AccessToken token, ProtocolMapperModel model, KeycloakSession session,
            UserSessionModel userSession, ClientSessionContext clientSession) {
        return restrict(token, userSession);
    }

    @Override public AccessToken transformIntrospectionToken(AccessToken token, ProtocolMapperModel model, KeycloakSession session,
            UserSessionModel userSession, ClientSessionContext clientSession) {
        return restrict(token, userSession);
    }

    static AccessToken restrict(AccessToken token, UserSessionModel userSession) {
        if (userSession.getNote(PasskeyEntryAuthenticator.HANDOFF_SESSION_NOTE) == null) return token;
        token.audience((String[]) null);
        token.setRealmAccess(null);
        token.setResourceAccess(new HashMap<>());
        token.getOtherClaims().remove("roles");
        token.getOtherClaims().put(CLAIM, true);
        return token;
    }
}
