package kz.zangar.identity.otp;

import org.keycloak.Config;
import org.keycloak.authentication.RequiredActionFactory;
import org.keycloak.authentication.RequiredActionProvider;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.KeycloakSessionFactory;

public class ChangePhoneActionFactory implements RequiredActionFactory {
    public static final String ID = "ZANGAR_CHANGE_PHONE";

    @Override public String getId() { return ID; }
    @Override public String getDisplayText() { return "ZANGAR: change phone number"; }
    @Override public boolean isOneTimeAction() { return true; }
    @Override public RequiredActionProvider create(KeycloakSession session) { return new ChangePhoneAction(); }
    @Override public void init(Config.Scope config) {}
    @Override public void postInit(KeycloakSessionFactory factory) {}
    @Override public void close() {}
}
