package com.zangar.platformcore.companies.infrastructure;

import com.zangar.platformcore.companies.domain.Company;
import com.zangar.platformcore.companies.domain.Profile;
import com.zangar.platformcore.companies.domain.ProfileData;
import java.sql.Array;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
@ConditionalOnProperty(name = "zangar.core.companies.enabled", havingValue = "true")
public class CompanyRepository {
    private final JdbcTemplate jdbc;

    CompanyRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** Serialises writers of the module until the transaction ends, so checks and publications cannot interleave. */
    public void lock() {
        jdbc.queryForList("SELECT pg_advisory_xact_lock(hashtext('platform-core.companies'))");
    }

    public Optional<Company> find(UUID id) {
        return jdbc.query("SELECT * FROM company WHERE id = ?", (rs, i) -> company(rs), id).stream().findFirst();
    }

    /** Companies after {@code after} in id order. */
    public List<Company> page(UUID after, int limit) {
        return jdbc.query("SELECT * FROM company WHERE id > ? ORDER BY id LIMIT ?", (rs, i) -> company(rs), after,
                limit);
    }

    public void save(Company company) {
        jdbc.update("""
                INSERT INTO company (id, name, name_overridden, deactivated, merged_into, published, version)
                VALUES (?, ?, ?, ?, ?, ?, ?) ON CONFLICT (id) DO UPDATE SET name = excluded.name,
                    name_overridden = excluded.name_overridden, deactivated = excluded.deactivated,
                    merged_into = excluded.merged_into, published = excluded.published, version = excluded.version,
                    updated_at = current_timestamp""",
                company.id(), company.name(), company.nameOverridden(), company.deactivated(), company.mergedInto(),
                company.published(), company.version());
    }

    public Optional<Profile> profile(String domain, UUID profileId) {
        return jdbc.query("SELECT * FROM company_profile WHERE domain = ? AND profile_id = ?",
                (rs, i) -> profile(rs), domain, profileId).stream().findFirst();
    }

    public List<Profile> profilesOf(UUID companyId) {
        return jdbc.query("SELECT * FROM company_profile WHERE company_id = ? ORDER BY domain, profile_id",
                (rs, i) -> profile(rs), companyId);
    }

    public List<Profile> profilesWithMember(String subject) {
        return jdbc.query("SELECT * FROM company_profile WHERE members @> ARRAY[?]::text[] ORDER BY domain, "
                + "profile_id", (rs, i) -> profile(rs), subject);
    }

    public void save(Profile profile) {
        ProfileData data = profile.data();
        jdbc.update(connection -> {
            PreparedStatement statement = connection.prepareStatement("""
                    INSERT INTO company_profile (domain, profile_id, company_id, origin_company_id, name, city_slug,
                        active, members, state, synced, version)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT (domain, profile_id) DO UPDATE SET
                        company_id = excluded.company_id, name = excluded.name, city_slug = excluded.city_slug,
                        active = excluded.active, members = excluded.members, state = excluded.state,
                        synced = excluded.synced, version = excluded.version, updated_at = current_timestamp""");
            statement.setString(1, profile.domain());
            statement.setObject(2, profile.profileId());
            statement.setObject(3, profile.companyId());
            statement.setObject(4, profile.originCompanyId());
            statement.setString(5, data.name());
            statement.setString(6, data.citySlug());
            statement.setBoolean(7, data.active());
            statement.setArray(8, connection.createArrayOf("text", data.members().toArray()));
            statement.setString(9, profile.state().name());
            statement.setBoolean(10, profile.synced());
            statement.setInt(11, profile.version());
            return statement;
        });
    }

    public void audit(String actor, String action, UUID companyId, UUID fromCompanyId, String domain, UUID profileId,
            String reason) {
        jdbc.update("INSERT INTO company_audit (actor, action, company_id, from_company_id, domain, profile_id, "
                + "reason) VALUES (?, ?, ?, ?, ?, ?, ?)", actor, action, companyId, fromCompanyId, domain, profileId,
                reason);
    }

    public List<Map<String, Object>> auditOf(UUID companyId) {
        return jdbc.queryForList("SELECT actor, action, company_id, from_company_id, domain, profile_id, reason, "
                + "created_at::text AS at FROM company_audit WHERE company_id = ? OR from_company_id = ? ORDER BY id",
                companyId, companyId);
    }

    private static Company company(ResultSet rs) throws SQLException {
        return new Company(rs.getObject("id", UUID.class), rs.getString("name"), rs.getBoolean("name_overridden"),
                rs.getBoolean("deactivated"), rs.getObject("merged_into", UUID.class), rs.getString("published"),
                rs.getInt("version"));
    }

    private static Profile profile(ResultSet rs) throws SQLException {
        Array members = rs.getArray("members");
        ProfileData data = new ProfileData(rs.getString("name"), rs.getString("city_slug"), rs.getBoolean("active"),
                Arrays.asList((String[]) members.getArray()));
        return new Profile(rs.getString("domain"), rs.getObject("profile_id", UUID.class),
                rs.getObject("company_id", UUID.class), rs.getObject("origin_company_id", UUID.class), data,
                Profile.State.valueOf(rs.getString("state")), rs.getBoolean("synced"), rs.getInt("version"));
    }
}
