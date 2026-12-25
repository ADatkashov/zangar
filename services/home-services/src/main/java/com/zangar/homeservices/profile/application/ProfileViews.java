package com.zangar.homeservices.profile.application;

import com.zangar.homeservices.account.infrastructure.IdentityAdminClient;
import com.zangar.homeservices.media.domain.PhotoStorage;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/**
 * The profile as every profile endpoint returns it. The phone lives in Identity and the avatar in the private photo
 * bucket: when either is not available the field is null and the profile is still served.
 */
@Component
public class ProfileViews {
    private final JdbcClient jdbc;
    private final IdentityAdminClient identities;
    private final PhotoStorage storage;

    public ProfileViews(JdbcClient jdbc, IdentityAdminClient identities, PhotoStorage storage) {
        this.jdbc = jdbc;
        this.identities = identities;
        this.storage = storage;
    }

    /** displayName is null until the user sets one; surname is optional; city falls back to the default city (almaty). */
    public record ProfileView(String displayName, String surname, String city, String phone, String avatarUrl) {}

    public ProfileView of(String subject) {
        String[] row = jdbc.sql("SELECT display_name, surname, city FROM user_profile WHERE subject = :s").param("s", subject)
                .query((rs, n) -> new String[]{rs.getString(1), rs.getString(2), rs.getString(3)})
                .optional().orElse(new String[]{null, null, null});
        return new ProfileView(row[0], row[1], row[2] == null ? "almaty" : row[2], phone(subject), avatarUrl(subject));
    }

    private String phone(String subject) {
        try {
            return identities.verifiedPhone(subject).orElse(null);
        } catch (RuntimeException e) {
            return null; // the client already logs the failure, without the phone
        }
    }

    private String avatarUrl(String subject) {
        var key = jdbc.sql("SELECT storage_key FROM user_avatar WHERE subject = :s AND status = 'uploaded'")
                .param("s", subject).query(String.class).optional();
        try {
            return key.map(k -> storage.viewUrl(k).url()).orElse(null);
        } catch (RuntimeException e) {
            return null;
        }
    }
}
