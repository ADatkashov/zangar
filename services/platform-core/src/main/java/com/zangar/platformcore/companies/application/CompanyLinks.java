package com.zangar.platformcore.companies.application;

import com.zangar.platformcore.companies.domain.Company;
import com.zangar.platformcore.companies.domain.Profile;
import com.zangar.platformcore.companies.infrastructure.CompanyRepository;
import com.zangar.platformcore.web.ApiException;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Operator decisions about company identity. Linking a profile to a company is the only way two domain tenants become
 * one company: nothing is matched by name, city or slug. Every change is audited with its reason and reversible.
 */
@Service
@ConditionalOnProperty(name = "zangar.core.companies.enabled", havingValue = "true")
public class CompanyLinks {
    private final CompanyRepository companies;
    private final CompanyState state;

    CompanyLinks(CompanyRepository companies, CompanyState state) {
        this.companies = companies;
        this.state = state;
    }

    public record View(Company.Status status, UUID id, String name, UUID mergedInto, int version,
            List<ProfileView> profiles) { }

    /** Members are counted, not listed. */
    public record ProfileView(String domain, UUID profileId, String name, String citySlug, boolean active,
            Profile.State state, int members) { }

    public List<View> list(UUID after, int limit) {
        return companies.page(after, Math.clamp(limit, 1, 200)).stream().map(this::view).toList();
    }

    public View get(UUID id) {
        return view(company(id));
    }

    public List<Map<String, Object>> history(UUID id) {
        return companies.auditOf(id);
    }

    /** {@code expectedCompanyId} is where the operator saw the profile; a stale view is refused. */
    @Transactional
    public View link(String actor, UUID targetId, String domain, UUID profileId, UUID expectedCompanyId,
            String reason) {
        requireReason(reason);
        companies.lock();
        Profile profile = liveProfile(domain, profileId);
        Company target = company(targetId);
        if (profile.companyId().equals(targetId)) {
            return view(target);
        }
        if (!profile.companyId().equals(expectedCompanyId)) {
            throw conflict("stale_version", "The profile was moved; read it again");
        }
        Company source = company(profile.companyId());
        if (target.status(companies.profilesOf(targetId)) != Company.Status.ACTIVE || source.deactivated()) {
            throw conflict("company_not_active", "Both companies must be active");
        }
        move(profile, source, targetId);
        companies.audit(actor, "company.link", targetId, source.id(), domain, profileId, reason);
        return view(company(targetId));
    }

    /** Returns a linked profile to the company that was created for it. */
    @Transactional
    public View unlink(String actor, String domain, UUID profileId, String reason) {
        requireReason(reason);
        companies.lock();
        Profile profile = liveProfile(domain, profileId);
        Company source = company(profile.companyId());
        UUID origin = profile.originCompanyId();
        if (source.id().equals(origin)) {
            return view(source);
        }
        if (source.deactivated()) {
            throw conflict("company_not_active", "Activate the company before unlinking");
        }
        move(profile, source, origin);
        companies.audit(actor, "company.unlink", origin, source.id(), domain, profileId, reason);
        return view(company(origin));
    }

    @Transactional
    public View rename(String actor, UUID id, String name, int version) {
        companies.lock();
        Company company = company(id);
        requireLive(company);
        if (name == null || name.isBlank() || name.length() > 200) {
            throw invalid("name");
        }
        if (company.version() != version) {
            throw conflict("stale_version", "The record was changed; read it again");
        }
        companies.save(new Company(id, name, true, company.deactivated(), null, company.published(), version));
        state.refresh(id);
        companies.audit(actor, "company.rename", id, null, null, null, null);
        return view(company(id));
    }

    @Transactional
    public View setDeactivated(String actor, UUID id, boolean deactivated, String reason) {
        requireReason(reason);
        companies.lock();
        Company company = company(id);
        requireLive(company);
        if (company.deactivated() != deactivated) {
            companies.save(new Company(id, company.name(), company.nameOverridden(), deactivated, null,
                    company.published(), company.version()));
            state.refresh(id);
            companies.audit(actor, deactivated ? "company.deactivate" : "company.activate", id, null, null, null,
                    reason);
        }
        return view(company(id));
    }

    private void move(Profile profile, Company source, UUID targetId) {
        Company target = company(targetId);
        companies.save(new Company(targetId, target.name(), target.nameOverridden(), target.deactivated(), null,
                target.published(), target.version()));
        companies.save(profile.movedTo(targetId));
        if (companies.profilesOf(source.id()).stream().noneMatch(p -> p.state() == Profile.State.LIVE)) {
            companies.save(new Company(source.id(), source.name(), source.nameOverridden(), source.deactivated(),
                    targetId, source.published(), source.version()));
        }
        state.refresh(source.id());
        state.refresh(targetId);
    }

    private View view(Company company) {
        List<Profile> profiles = companies.profilesOf(company.id());
        return new View(company.status(profiles), company.id(), company.name(), company.mergedInto(),
                company.version(), profiles.stream().map(p -> new ProfileView(p.domain(), p.profileId(),
                        p.data().name(), p.data().citySlug(), p.data().active(), p.state(),
                        p.data().members().size())).toList());
    }

    private Company company(UUID id) {
        return companies.find(id).orElseThrow(CompanyLinks::notFound);
    }

    private Profile liveProfile(String domain, UUID profileId) {
        return companies.profile(domain, profileId).filter(p -> p.state() == Profile.State.LIVE)
                .orElseThrow(CompanyLinks::notFound);
    }

    private void requireLive(Company company) {
        Company.Status status = company.status(companies.profilesOf(company.id()));
        if (status != Company.Status.ACTIVE && status != Company.Status.DEACTIVATED) {
            throw conflict("company_not_active", "The company has no live profile");
        }
    }

    private static void requireReason(String reason) {
        if (reason == null || reason.isBlank() || reason.length() > 500) {
            throw invalid("reason");
        }
    }

    private static ApiException invalid(String field) {
        return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid field: " + field);
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "not_found", "Resource not found");
    }
}
