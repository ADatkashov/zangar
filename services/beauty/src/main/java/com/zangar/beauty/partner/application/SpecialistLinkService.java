package com.zangar.beauty.partner.application;

import org.springframework.transaction.annotation.Transactional;
import com.zangar.beauty.partner.domain.InviteAcceptance;
import com.zangar.beauty.partner.domain.InviteCode;
import com.zangar.beauty.partner.domain.MeView;
import com.zangar.beauty.partner.domain.ProRoleStatus;
import com.zangar.beauty.partner.infrastructure.SpecialistAccountRepository;
import com.zangar.beauty.partner.infrastructure.SpecialistAccountRepository.Account;
import com.zangar.beauty.partner.infrastructure.SpecialistAccountRepository.Invite;
import com.zangar.beauty.partner.infrastructure.SpecialistRepository;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Redeems an invite code for the calling account. Every refusal of a code looks the same, so nothing
 * about salons, specialists or codes can be probed.
 */
@Service
public class SpecialistLinkService {
    static final int MAX_FAILURES = 5;
    static final Duration FAILURE_WINDOW = Duration.ofMinutes(15);

    private final SpecialistAccountRepository accounts;
    private final SpecialistRepository specialists;
    private final ProRoleService proRoles;
    private final TransactionTemplate tx;
    private final Clock clock;

    SpecialistLinkService(SpecialistAccountRepository accounts, SpecialistRepository specialists,
                          PlatformTransactionManager txManager, Clock clock, ProRoleService proRoles) {
        this.proRoles = proRoles;
        this.accounts = accounts;
        this.specialists = specialists;
        this.tx = new TransactionTemplate(txManager);
        this.clock = clock;
    }

    /**
     * @param holdsProRole the caller's token already carries {@code pro}; otherwise a fresh redemption requests it.
     *                     A repeated redemption only retries a request still pending, so a role taken away later is
     *                     not restored by replaying an old code.
     */
    public InviteAcceptance accept(Jwt jwt, InviteAccept body, boolean holdsProRole) {
        String subject = jwt.getSubject();
        // The refusal is thrown outside the transaction: the recorded failure must survive it.
        MeView me = tx.execute(status -> redeem(subject, InviteCode.hash(body.code()), holdsProRole))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "invite_invalid", "The invite code is not valid"));
        if (holdsProRole) return InviteAcceptance.of(me, ProRoleStatus.GRANTED);
        proRoles.attempt(subject);
        return InviteAcceptance.of(me, proRoles.status(subject));
    }

    private Optional<MeView> redeem(String subject, String codeHash, boolean holdsProRole) {
        accounts.lockAttempts(subject);
        Instant now = clock.instant();
        if (accounts.failuresSince(subject, now.minus(FAILURE_WINDOW)) >= MAX_FAILURES) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "invite_rate_limited", "Too many attempts, try again later");
        }
        Invite found = accounts.findInvite(codeHash, now).orElse(null);
        Account target = found == null ? null : accounts.lock(found.specialistId()).orElse(null);
        // Read again under the specialist lock: it may have been revoked or redeemed meanwhile.
        Invite invite = target == null ? null : accounts.findInvite(codeHash, now).orElse(null);
        if (invite != null && subject.equals(invite.acceptedBy()) && subject.equals(target.subject())) {
            return specialists.findProfile(target.id()); // a retry of a successful redemption
        }
        if (invite == null || !invite.open() || !target.active() || target.subject() != null) {
            accounts.addFailure(subject, now);
            return Optional.empty();
        }
        releaseFormerEmployment(subject);
        accounts.setSubject(target.id(), subject);
        accounts.markAccepted(invite.id(), subject, now);
        accounts.addEvent(target.id(), target.partnerId(), "pro", subject, "linked", invite.id());
        if (!holdsProRole) proRoles.request(subject, target.id(), target.partnerId());
        return specialists.findProfile(target.id());
    }

    /**
     * One account serves one salon; a salon that deactivated the person no longer holds it. Also called for an
     * employment kept on another shard, in a transaction of its own there.
     */
    @Transactional
    public void releaseFormerEmployment(String subject) {
        accounts.bySubject(subject).ifPresent(current -> {
            if (current.active()) {
                throw new ApiException(HttpStatus.CONFLICT, "already_linked", "This account is already linked to a specialist");
            }
            accounts.setSubject(current.id(), null);
            accounts.addEvent(current.id(), current.partnerId(), "pro", subject, "unlinked", null);
        });
    }
}
