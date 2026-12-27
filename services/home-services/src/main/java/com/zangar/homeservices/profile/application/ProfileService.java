package com.zangar.homeservices.profile.application;

import com.zangar.homeservices.profile.application.ProfileViews.ProfileView;
import com.zangar.homeservices.profile.infrastructure.ProfileRepository;
import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** Changes to the signed-in user's own display name and city. */
@Service
public class ProfileService {
    private final ProfileRepository profiles;
    private final ProfileViews views;

    ProfileService(ProfileRepository profiles, ProfileViews views) {
        this.profiles = profiles;
        this.views = views;
    }

    public ProfileView get(String subject) {
        return views.of(subject);
    }

    public ProfileView rename(String subject, String displayName, String newSurname) {
        String name = displayName.strip();
        if (name.isEmpty()) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_profile", "Name is required");
        String surname = newSurname == null || newSurname.isBlank() ? null : newSurname.strip();
        if (surname == null) {
            surname = profiles.surname(subject).orElse(null);
        }
        profiles.saveName(subject, name, surname);
        return views.of(subject);
    }

    public ProfileView selectCity(String subject, String city) {
        String slug = city.strip().toLowerCase();
        if (!profiles.activeCity(slug)) throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        profiles.saveCity(subject, slug);
        return views.of(subject);
    }
}
