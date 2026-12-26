package kz.zangar.identity.passkey;

import java.util.List;
import org.keycloak.Config;
import org.keycloak.authentication.Authenticator;
import org.keycloak.authentication.AuthenticatorFactory;
import org.keycloak.models.AuthenticationExecutionModel.Requirement;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.KeycloakSessionFactory;
import org.keycloak.provider.ProviderConfigProperty;

public class PasskeyEntryAuthenticatorFactory implements AuthenticatorFactory {
    public static final String ID = "zangar-passkey-entry";

    @Override public String getId() { return ID; }
    @Override public String getDisplayType() { return "ZANGAR passkey entry"; }
    @Override public String getHelpText() { return "Passkey-first sign-in and the app's passkey registration handoff."; }
    @Override public String getReferenceCategory() { return "zangar-passkey-entry"; }
    @Override public boolean isConfigurable() { return false; }
    @Override public boolean isUserSetupAllowed() { return false; }
    @Override public Requirement[] getRequirementChoices() {
        return new Requirement[] {Requirement.REQUIRED, Requirement.ALTERNATIVE, Requirement.DISABLED};
    }
    @Override public List<ProviderConfigProperty> getConfigProperties() { return List.of(); }
    @Override public Authenticator create(KeycloakSession session) { return new PasskeyEntryAuthenticator(session); }
    @Override public void init(Config.Scope config) {}
    @Override public void postInit(KeycloakSessionFactory factory) {}
    @Override public void close() {}
}
