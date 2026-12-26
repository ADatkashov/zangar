package com.zangar.homeservices.profile.application;

import com.zangar.homeservices.shared.Defaults;
import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.profile.infrastructure.ProfileRepository;
import org.springframework.stereotype.Component;

/**
 * The profile as every profile endpoint returns it. The phone lives in Identity and the avatar in the private photo
 * bucket: when either is not available the field is null and the profile is still served.
 */
@Component
public class ProfileViews {
    private final ProfileRepository profiles;
    private final IdentityAdminClient identities;
    private final PhotoStorage storage;

    public ProfileViews(ProfileRepository profiles, IdentityAdminClient identities, PhotoStorage storage) {
        this.profiles = profiles;
        this.identities = identities;
        this.storage = storage;
    }

    /** displayName is null until the user sets one; surname is optional; city falls back to the default city (almaty). */
    public record ProfileView(String displayName, String surname, String city, String phone, String avatarUrl) {}

    public ProfileView of(String subject) {
        String[] row = profiles.row(subject);
        return new ProfileView(row[0], row[1], row[2] == null ? Defaults.CITY : row[2], phone(subject), avatarUrl(subject));
    }

    private String phone(String subject) {
        try {
            return identities.verifiedPhone(subject).orElse(null);
        } catch (RuntimeException e) {
            return null; // the client already logs the failure, without the phone
        }
    }

    private String avatarUrl(String subject) {
        var key = profiles.uploadedAvatarKey(subject);
        try {
            return key.map(k -> storage.viewUrl(k).url()).orElse(null);
        } catch (RuntimeException e) {
            return null;
        }
    }
}
