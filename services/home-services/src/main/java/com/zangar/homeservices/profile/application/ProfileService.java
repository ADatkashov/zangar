package com.zangar.homeservices.profile.application;

import com.zangar.homeservices.shared.GlobalSync;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import com.zangar.homeservices.profile.application.ProfileViews.ProfileView;
import com.zangar.homeservices.profile.infrastructure.ProfileRepository;
import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** Changes to the signed-in user's own display name and city. The view asks Identity, so it is built after the transaction. */
@Service
public class ProfileService {
    private final ProfileRepository profiles;
    private final ProfileViews views;

    private final GlobalSync global;

    private final TransactionTemplate tx;

    ProfileService(ProfileRepository profiles, ProfileViews views, GlobalSync global, PlatformTransactionManager transactions) {
        this.tx = new TransactionTemplate(transactions);
        this.global = global;
        this.profiles = profiles;
        this.views = views;
    }

    public ProfileView get(String subject) {
        return views.of(subject);
    }

    public ProfileView rename(String subject, String displayName, String newSurname) {
        String name = displayName.strip();
        if (name.isEmpty()) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_profile", "Name is required");
        String given = newSurname == null || newSurname.isBlank() ? null : newSurname.strip();
        tx.executeWithoutResult(status -> {
            profiles.saveName(subject, name, given != null ? given : profiles.surname(subject).orElse(null));
            global.changed(GlobalSync.Record.PROFILE, subject);
        });
        return views.of(subject);
    }

    public ProfileView selectCity(String subject, String city) {
        String slug = city.strip().toLowerCase();
        tx.executeWithoutResult(status -> {
            if (!profiles.activeCity(slug)) throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
            profiles.saveCity(subject, slug);
            global.changed(GlobalSync.Record.PROFILE, subject);
        });
        return views.of(subject);
    }
}
