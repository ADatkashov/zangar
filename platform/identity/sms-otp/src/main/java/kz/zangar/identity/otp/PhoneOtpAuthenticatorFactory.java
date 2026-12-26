package kz.zangar.identity.otp;

import java.util.List;
import org.keycloak.Config;
import org.keycloak.authentication.Authenticator;
import org.keycloak.authentication.AuthenticatorFactory;
import org.keycloak.models.AuthenticationExecutionModel.Requirement;
import org.keycloak.models.KeycloakSession;
import org.keycloak.models.KeycloakSessionFactory;
import org.keycloak.provider.ProviderConfigProperty;

public class PhoneOtpAuthenticatorFactory implements AuthenticatorFactory {
    public static final String ID = "zangar-phone-otp";

    @Override public String getId() { return ID; }
    @Override public String getDisplayType() { return "ZANGAR Phone OTP"; }
    @Override public String getReferenceCategory() { return "otp"; }
    @Override public boolean isConfigurable() { return true; }
    @Override public boolean isUserSetupAllowed() { return false; }
    @Override public String getHelpText() { return "Passwordless sign-in: E.164 phone number, one-time SMS code, optional self-registration."; }
    @Override public Requirement[] getRequirementChoices() { return new Requirement[]{Requirement.REQUIRED, Requirement.ALTERNATIVE, Requirement.DISABLED}; }

    @Override public List<ProviderConfigProperty> getConfigProperties() {
        OtpConfig d = OtpConfig.defaults();
        return List.of(
                prop("otp.length", "Code length", String.valueOf(d.length())),
                prop("otp.ttl", "Code lifetime (s)", String.valueOf(d.ttlSeconds())),
                prop("otp.resend.cooldown", "Resend cooldown (s)", String.valueOf(d.resendCooldownSeconds())),
                prop("otp.max.attempts", "Max verification attempts", String.valueOf(d.maxAttempts())),
                prop("otp.rate.phone.hour", "Max SMS per phone per hour", String.valueOf(d.sendsPerPhonePerHour())),
                prop("otp.rate.ip.hour", "Max SMS per client IP per hour", String.valueOf(d.sendsPerIpPerHour())),
                prop("otp.allow.registration", "Create an account for an unknown verified number", String.valueOf(d.allowRegistration())),
                prop("otp.default.country", "Default country calling code", d.defaultCountryCode()),
                // Temporary DEV test elevation (scripts/dev_otp_limits.py, OtpConfig.phoneSendLimit). They must be declared:
                // Keycloak masks the values of undeclared keys in the admin API, which the drift check and the restore read.
                prop("otp.elevated.phone.hour", "DEV tests only: temporary SMS per synthetic phone per hour", ""),
                prop("otp.elevated.until", "DEV tests only: elevation expiry (epoch seconds)", ""),
                prop("otp.elevated.by", "DEV tests only: who set the elevation", ""));
    }

    private static ProviderConfigProperty prop(String name, String label, String def) {
        ProviderConfigProperty p = new ProviderConfigProperty();
        p.setName(name);
        p.setLabel(label);
        p.setType(ProviderConfigProperty.STRING_TYPE);
        p.setDefaultValue(def);
        return p;
    }

    @Override public Authenticator create(KeycloakSession session) { return new PhoneOtpAuthenticator(); }

    @Override public void init(Config.Scope config) {
        // Throws (aborting server start) for FakeSmsProvider outside local/dev/test, for a bypass code, or a missing pepper.
        Settings.load(System::getenv);
    }

    @Override public void postInit(KeycloakSessionFactory factory) {}
    @Override public void close() {}
}
