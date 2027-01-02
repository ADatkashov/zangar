package com.zangar.platformcore.companies.api;

import com.zangar.platformcore.companies.application.CompanyImport;
import com.zangar.platformcore.companies.application.CompanyLinks;
import com.zangar.platformcore.companies.application.CompanyProfiles;
import com.zangar.platformcore.web.ControlAccess;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control: company data is business data of several domains, so reading needs the module's admin too. */
@RestController
@RequestMapping("/api/v1/control")
@ConditionalOnProperty(name = "zangar.core.companies.enabled", havingValue = "true")
public class ControlCompanyController {
    private final CompanyLinks companies;
    private final CompanyImport imports;
    private final CompanyProfiles profiles;
    private final ControlAccess access;

    ControlCompanyController(CompanyLinks companies, CompanyImport imports, CompanyProfiles profiles,
            @Qualifier("companyAccess") ControlAccess access) {
        this.profiles = profiles;
        this.companies = companies;
        this.imports = imports;
        this.access = access;
    }

    record Rename(String name, int version) { }

    record Reason(String reason) { }

    record Link(String domain, UUID profileId, UUID expectedCompanyId, String reason) { }

    record Unlink(String domain, UUID profileId, String reason) { }

    @GetMapping("/companies")
    List<CompanyLinks.View> list(@AuthenticationPrincipal Jwt token,
            @RequestParam(defaultValue = "00000000-0000-0000-0000-000000000000") UUID after,
            @RequestParam(defaultValue = "50") int limit) {
        access.admin(token);
        return companies.list(after, limit);
    }

    @GetMapping("/companies/{id}")
    CompanyLinks.View get(@AuthenticationPrincipal Jwt token, @PathVariable UUID id) {
        access.admin(token);
        return companies.get(id);
    }

    @GetMapping("/companies/{id}/audit")
    List<Map<String, Object>> history(@AuthenticationPrincipal Jwt token, @PathVariable UUID id) {
        access.admin(token);
        return companies.history(id);
    }

    @PutMapping("/companies/{id}")
    CompanyLinks.View rename(@AuthenticationPrincipal Jwt token, @PathVariable UUID id, @RequestBody Rename request) {
        return companies.rename(access.admin(token), id, request.name(), request.version());
    }

    @PostMapping("/companies/{id}/deactivate")
    CompanyLinks.View deactivate(@AuthenticationPrincipal Jwt token, @PathVariable UUID id,
            @RequestBody Reason request) {
        return companies.setDeactivated(access.admin(token), id, true, request.reason());
    }

    @PostMapping("/companies/{id}/activate")
    CompanyLinks.View activate(@AuthenticationPrincipal Jwt token, @PathVariable UUID id,
            @RequestBody Reason request) {
        return companies.setDeactivated(access.admin(token), id, false, request.reason());
    }

    @PostMapping("/companies/{id}/links")
    CompanyLinks.View link(@AuthenticationPrincipal Jwt token, @PathVariable UUID id, @RequestBody Link request) {
        return companies.link(access.admin(token), id, request.domain(), request.profileId(),
                request.expectedCompanyId(), request.reason());
    }

    @PostMapping("/company-unlinks")
    CompanyLinks.View unlink(@AuthenticationPrincipal Jwt token, @RequestBody Unlink request) {
        return companies.unlink(access.admin(token), request.domain(), request.profileId(), request.reason());
    }

    record Member(String subject) { }

    record Erased(int profiles) { }

    /** Account deletion until the identity module drives it: removes one person from every membership held here. */
    @PostMapping("/company-member-erasures")
    Erased eraseMember(@AuthenticationPrincipal Jwt token, @RequestBody Member request) {
        return new Erased(profiles.forgetSubject(access.admin(token), request.subject()));
    }

    @PostMapping("/company-imports")
    CompanyImport.Report importProfiles(@AuthenticationPrincipal Jwt token,
            @RequestBody CompanyImport.Export export) {
        return imports.apply(access.admin(token), export);
    }

    @PostMapping("/company-imports/verify")
    CompanyImport.Difference verify(@AuthenticationPrincipal Jwt token, @RequestBody CompanyImport.Export export) {
        access.admin(token);
        return imports.verify(export);
    }

    @PostMapping("/company-imports/{id}/rollback")
    CompanyImport.Rollback rollback(@AuthenticationPrincipal Jwt token, @PathVariable UUID id) {
        return imports.rollback(access.admin(token), id);
    }
}
