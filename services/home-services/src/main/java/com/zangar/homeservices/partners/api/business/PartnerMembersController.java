package com.zangar.homeservices.partners.api.business;

import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.application.PartnerAudit;
import com.zangar.homeservices.partners.domain.PartnerRole;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** ADR 015 step 3: the caller's role and permissions, the member list and role changes inside one business. */
@RestController
@RequestMapping("/api/v1/partner")
class PartnerMembersController {
    private final JdbcClient db;
    PartnerMembersController(JdbcClient db) { this.db = db; }

    record Member(String id, String role, OffsetDateTime joinedAt, UUID specialistId) {}

    /** What the caller may do; the app shows or hides actions from this, the server still enforces every call. */
    @GetMapping("/access")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Map<String, Object> access(@AuthenticationPrincipal Jwt jwt) {
        PartnerAccess.Membership m = PartnerAccess.membership(db, jwt.getSubject());
        List<String> permissions = Arrays.stream(Permission.values())
                .filter(p -> PartnerAccess.allows(m.role(), p)).map(Enum::name).toList();
        return Map.of("role", m.role().name(), "permissions", permissions);
    }

    @GetMapping("/members")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<Member> members(@AuthenticationPrincipal Jwt jwt) {
        var partner = PartnerAccess.require(db, jwt.getSubject(), Permission.MEMBERS_INVITE_LOW);
        return db.sql("SELECT subject, role, created_at, specialist_id FROM partner_member WHERE partner_id = :p ORDER BY created_at, subject")
                .param("p", partner)
                .query((rs, n) -> new Member(rs.getString("subject"), rs.getString("role"),
                        rs.getObject("created_at", OffsetDateTime.class), rs.getObject("specialist_id", UUID.class))).list();
    }

    record RoleChange(String role) {}

    @PutMapping("/members/{id}/role")
    @org.springframework.transaction.annotation.Transactional
    @PreAuthorize("hasAuthority('ROLE_business')")
    Member changeRole(@AuthenticationPrincipal Jwt jwt, @PathVariable String id, @RequestBody RoleChange body) {
        var partner = PartnerAccess.require(db, jwt.getSubject(), Permission.MEMBERS_MANAGE);
        PartnerRole role;
        try {
            role = PartnerRole.valueOf(body == null || body.role() == null ? "" : body.role());
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown role");
        }
        if (role != PartnerRole.OWNER && db.sql("SELECT EXISTS(SELECT 1 FROM partner_member WHERE subject = :s AND partner_id = :p AND role = 'OWNER')")
                    .param("s", id).param("p", partner).query(Boolean.class).single()
                && !db.sql("SELECT EXISTS(SELECT 1 FROM partner_member WHERE partner_id = :p AND role = 'OWNER' AND subject <> :s)")
                    .param("s", id).param("p", partner).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.CONFLICT, "last_owner", "A business keeps at least one owner");
        }
        try {
            int n = db.sql("UPDATE partner_member SET role = :r WHERE subject = :s AND partner_id = :p")
                    .param("r", role.name()).param("s", id).param("p", partner).update();
            if (n == 0) throw new ApiException(HttpStatus.NOT_FOUND, "member_not_found", "No such member");
        } catch (DataIntegrityViolationException e) {
            throw new ApiException(HttpStatus.CONFLICT, "last_owner", "A business keeps at least one owner");
        }
        PartnerAudit.record(db, partner, jwt.getSubject(), "ROLE_CHANGED", id, role.name());
        return db.sql("SELECT subject, role, created_at, specialist_id FROM partner_member WHERE subject = :s").param("s", id)
                .query((rs, n) -> new Member(rs.getString("subject"), rs.getString("role"),
                        rs.getObject("created_at", OffsetDateTime.class), rs.getObject("specialist_id", UUID.class))).single();
    }

    record SpecialistLink(UUID specialistId) {}

    /** Links a member account to one of the business's own specialists (or unlinks with null). OWNER only. */
    @PutMapping("/members/{id}/specialist")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @org.springframework.transaction.annotation.Transactional
    Member linkSpecialist(@AuthenticationPrincipal Jwt jwt, @PathVariable String id, @RequestBody SpecialistLink body) {
        var partner = PartnerAccess.require(db, jwt.getSubject(), Permission.MEMBERS_MANAGE);
        String role = db.sql("SELECT role FROM partner_member WHERE subject = :s AND partner_id = :p").param("s", id).param("p", partner)
                .query(String.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "member_not_found", "No such member"));
        UUID spec = body == null ? null : body.specialistId();
        if (spec != null) {
            if (!db.sql("SELECT EXISTS(SELECT 1 FROM specialist WHERE id = :i AND partner_id = :p)").param("i", spec).param("p", partner)
                    .query(Boolean.class).single()) {
                throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "No such specialist in this business");
            }
            if (db.sql("SELECT EXISTS(SELECT 1 FROM partner_member WHERE specialist_id = :i AND subject <> :s)").param("i", spec).param("s", id)
                    .query(Boolean.class).single()) {
                throw new ApiException(HttpStatus.CONFLICT, "specialist_taken", "This specialist is already linked to another member");
            }
        }
        db.sql("UPDATE partner_member SET specialist_id = :i WHERE subject = :s").param("i", spec).param("s", id).update();
        PartnerAudit.record(db, partner, jwt.getSubject(), spec == null ? "SPECIALIST_UNLINKED" : "SPECIALIST_LINKED", id, role);
        return db.sql("SELECT subject, role, created_at, specialist_id FROM partner_member WHERE subject = :s").param("s", id)
                .query((rs, n) -> new Member(rs.getString("subject"), rs.getString("role"),
                        rs.getObject("created_at", OffsetDateTime.class), rs.getObject("specialist_id", UUID.class))).single();
    }
}
