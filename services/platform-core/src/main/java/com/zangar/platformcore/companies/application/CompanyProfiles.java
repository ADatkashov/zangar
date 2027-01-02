package com.zangar.platformcore.companies.application;

import com.zangar.platformcore.companies.domain.Company;
import com.zangar.platformcore.companies.domain.Profile;
import com.zangar.platformcore.companies.domain.ProfileData;
import com.zangar.platformcore.companies.infrastructure.CompanyImportRepository;
import com.zangar.platformcore.companies.infrastructure.CompanyRepository;
import com.zangar.platformcore.web.ApiException;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Domain profiles: created, updated and erased from what the domain reports. A new profile gets its own company. */
@Service
@ConditionalOnProperty(name = "zangar.core.companies.enabled", havingValue = "true")
public class CompanyProfiles {
    private final CompanyRepository companies;
    private final CompanyImportRepository imports;
    private final CompanyState state;

    CompanyProfiles(CompanyRepository companies, CompanyImportRepository imports, CompanyState state) {
        this.companies = companies;
        this.imports = imports;
        this.state = state;
    }

    /** The domain's current state of a profile. False when the profile was erased: erasure is final. */
    @Transactional
    public boolean report(String domain, UUID profileId, ProfileData data) {
        companies.lock();
        Profile current = companies.profile(domain, profileId).orElse(null);
        if (current != null && current.state() == Profile.State.ERASED) {
            return false;
        }
        if (current != null && current.state() == Profile.State.LIVE && current.data().equals(data)) {
            if (!current.synced()) {
                companies.save(new Profile(domain, profileId, current.companyId(), current.originCompanyId(), data,
                        current.state(), true, current.version()));
            }
            return true;
        }
        write(domain, profileId, data, current, true);
        return true;
    }

    /** Removes what the platform holds about a profile; the company goes with its last one. */
    @Transactional
    public void erase(String domain, UUID profileId) {
        companies.lock();
        Profile current = companies.profile(domain, profileId).orElse(null);
        if (current == null) {
            // Remembered, so that a stale export cannot bring it back. Nothing was published about it.
            UUID companyId = newCompany(domain, profileId);
            companies.save(new Profile(domain, profileId, companyId, companyId,
                    new ProfileData(null, null, false, List.of()), Profile.State.ERASED, true, 1));
        } else if (current.state() != Profile.State.ERASED) {
            remove(current, Profile.State.ERASED);
        }
        imports.forget(domain, profileId);
    }

    /** Erasure of one person, for account deletion: removed from every membership and kept rollback value. */
    @Transactional
    public int forgetSubject(String actor, String subject) {
        if (subject == null || subject.isBlank() || subject.length() > 128) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid field: subject");
        }
        companies.lock();
        List<Profile> affected = companies.profilesWithMember(subject);
        for (Profile p : affected) {
            ProfileData data = p.data();
            companies.save(new Profile(p.domain(), p.profileId(), p.companyId(), p.originCompanyId(),
                    new ProfileData(data.name(), data.citySlug(), data.active(),
                            data.members().stream().filter(m -> !m.equals(subject)).toList()),
                    p.state(), p.synced(), p.version() + 1));
            // The person is not named: the audit is kept after the erasure.
            companies.audit(actor, "company.member_erased", p.companyId(), null, p.domain(), p.profileId(), null);
        }
        imports.forgetSubject(subject);
        return affected.size();
    }

    /** Domains in which a person is still a member of a company profile. */
    @Transactional
    public Set<String> domainsWithMember(String subject) {
        return companies.profilesWithMember(subject).stream().map(Profile::domain).collect(Collectors.toSet());
    }

    /** Creates or replaces a live profile. The caller holds the module lock. */
    Profile write(String domain, UUID profileId, ProfileData data, Profile current, boolean synced) {
        Profile profile;
        if (current == null) {
            UUID companyId = newCompany(domain, profileId);
            profile = new Profile(domain, profileId, companyId, companyId, data, Profile.State.LIVE, synced, 1);
        } else {
            profile = new Profile(domain, profileId, current.companyId(), current.originCompanyId(), data,
                    Profile.State.LIVE, synced || current.synced(), current.version() + 1);
        }
        companies.save(profile);
        state.refresh(profile.companyId());
        return profile;
    }

    private UUID newCompany(String domain, UUID profileId) {
        UUID companyId = Company.idFor(domain, profileId, companies.find(profileId).isPresent());
        companies.save(new Company(companyId, null, false, false, null, null, 0));
        return companyId;
    }

    void remove(Profile current, Profile.State as) {
        companies.save(new Profile(current.domain(), current.profileId(), current.companyId(),
                current.originCompanyId(), new ProfileData(null, null, false, List.of()), as, current.synced(),
                current.version() + 1));
        state.refresh(current.companyId());
    }
}
