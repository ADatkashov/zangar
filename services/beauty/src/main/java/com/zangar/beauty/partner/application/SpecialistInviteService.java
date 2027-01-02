package com.zangar.beauty.partner.application;

import com.zangar.beauty.partner.domain.InviteCode;
import com.zangar.beauty.partner.domain.InviteView;
import com.zangar.beauty.partner.infrastructure.SpecialistAccountRepository;
import com.zangar.beauty.partner.infrastructure.SpecialistAccountRepository.Account;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The salon's side of the account link: issue, revoke and undo. */
@Service
public class SpecialistInviteService {
    private final SpecialistAccountRepository accounts;
    private final TenantAccess tenants;
    private final Clock clock;

    SpecialistInviteService(SpecialistAccountRepository accounts, TenantAccess tenants, Clock clock) {
        this.accounts = accounts;
        this.tenants = tenants;
        this.clock = clock;
    }

    /** A new code replaces any earlier one. */
    @Transactional
    public InviteView invite(Jwt jwt, UUID specialistId) {
        Account account = own(jwt, specialistId);
        if (account.subject() != null) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The specialist account is already linked");
        }
        if (!account.active()) {
            throw new ApiException(HttpStatus.CONFLICT, "specialist_deactivated", "The specialist was deactivated by the company");
        }
        Instant now = clock.instant();
        Instant expires = now.plus(InviteCode.LIFETIME);
        String code = InviteCode.generate();
        UUID inviteId = UUID.randomUUID();
        accounts.revokeOpenInvites(specialistId, now);
        accounts.insertInvite(inviteId, specialistId, account.partnerId(), InviteCode.hash(code), jwt.getSubject(), expires);
        accounts.addEvent(specialistId, account.partnerId(), "business", jwt.getSubject(), "invited", inviteId);
        return new InviteView(specialistId, code, expires.atOffset(ZoneOffset.UTC));
    }

    @Transactional
    public void revoke(Jwt jwt, UUID specialistId) {
        Account account = own(jwt, specialistId);
        if (accounts.revokeOpenInvites(specialistId, clock.instant()) > 0) {
            accounts.addEvent(specialistId, account.partnerId(), "business", jwt.getSubject(), "invite_revoked", null);
        }
    }

    /** Removes the linked account, e.g. when the wrong person received the code. */
    @Transactional
    public void unlink(Jwt jwt, UUID specialistId) {
        Account account = own(jwt, specialistId);
        if (account.subject() == null) return;
        accounts.setSubject(specialistId, null);
        accounts.addEvent(specialistId, account.partnerId(), "business", jwt.getSubject(), "unlinked", null);
    }

    private Account own(Jwt jwt, UUID specialistId) {
        UUID partnerId = tenants.partnerOf(jwt).id();
        return accounts.lock(specialistId)
                .filter(account -> account.partnerId().equals(partnerId))
                .orElseThrow(BusinessSpecialistService::notFound);
    }
}
