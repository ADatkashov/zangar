package com.zangar.homeservices.profile.infrastructure;

import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The user_profile row and the avatar key it is shown with. */
@Repository
public class ProfileRepository {
    private final JdbcClient jdbc;

    ProfileRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** display name, surname, city; all null when there is no row. */
    public String[] row(String subject) {
        String[] row = jdbc.sql("SELECT display_name, surname, city FROM user_profile WHERE subject = :s").param("s", subject)
                .query((rs, n) -> new String[]{rs.getString(1), rs.getString(2), rs.getString(3)})
                .optional().orElse(new String[]{null, null, null});
        return row;
    }

    public Optional<String> uploadedAvatarKey(String subject) {
        return jdbc.sql("SELECT storage_key FROM user_avatar WHERE subject = :s AND status = 'uploaded'")
                .param("s", subject).query(String.class).optional();
    }

    public Optional<String> surname(String subject) {
        return jdbc.sql("SELECT surname FROM user_profile WHERE subject = :s")
                .param("s", subject).query(String.class).optional();
    }

    public void saveName(String subject, String name, String surname) {
        jdbc.sql("INSERT INTO user_profile(subject, display_name, surname) VALUES (:s, :n, :sn) ON CONFLICT (subject) DO UPDATE SET display_name = EXCLUDED.display_name, surname = EXCLUDED.surname, updated_at = current_timestamp")
                .param("s", subject).param("n", name).param("sn", surname).update();
    }

    public boolean activeCity(String slug) {
        return jdbc.sql("SELECT 1 FROM city WHERE slug = :c AND active")
                .param("c", slug).query(Integer.class).optional().isPresent();
    }

    public void saveCity(String subject, String slug) {
        jdbc.sql("INSERT INTO user_profile(subject, city) VALUES (:s, :c) ON CONFLICT (subject) DO UPDATE SET city = EXCLUDED.city, updated_at = current_timestamp")
                .param("s", subject).param("c", slug).update();
    }
}
