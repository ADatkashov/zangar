package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.PromoCodeService;
import com.zangar.homeservices.marketing.application.PromoModels.PromoView;
import com.zangar.homeservices.marketing.domain.PromoDefinitionRules;
import com.zangar.homeservices.marketing.infrastructure.PromoCodeRepository;

/**
 * Editing and re-activation of a promo code (slot 086). The code, funding, partner, personal target and campaign are
 * immutable; what else may change is decided by {@link PromoDefinitionRules}.
 */
@Service
public class PromoEditService {
    public record Edit(String kind, long value, String audienceRule, String serviceCode, Long minOrderTenge, Long maxDiscountTenge,
                OffsetDateTime startsAt, OffsetDateTime endsAt, Integer totalLimit, Integer perUserLimit, Long budgetTenge, Boolean stackable) {}

    private final PromoCodeRepository repository;
    private final PromoCodeService promos;

    PromoEditService(PromoCodeRepository repository, PromoCodeService promos) {
        this.repository = repository;
        this.promos = promos;
    }

    private PromoDefinitionRules.Current lock(UUID id) {
        return repository.lockForEdit(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "promo_not_found", "Promo code not found"));
    }

    @Transactional
    public PromoView edit(UUID id, Edit in) {
        PromoDefinitionRules.Current cur = lock(id);
        long min = in.minOrderTenge() == null ? 0L : in.minOrderTenge();
        String audience = in.audienceRule() == null ? "any" : in.audienceRule();
        boolean stackable = in.stackable() != null && in.stackable();
        PromoDefinitionRules.requireEditable(cur, in.kind(), in.value(), audience, in.serviceCode(), min, in.startsAt(), in.endsAt(),
                stackable, in.totalLimit(), in.budgetTenge());
        try {
            repository.update(id, in.kind(), in.value(), audience, in.serviceCode(), min, in.maxDiscountTenge(), in.startsAt(), in.endsAt(),
                    in.totalLimit(), in.perUserLimit() == null ? 1 : in.perUserLimit(), in.budgetTenge(), stackable);
        } catch (DataIntegrityViolationException e) {
            throw PromoDefinitionRules.unprocessable("invalid_promo", "The promo parameters are invalid");
        }
        return promos.view(id);
    }

    /** Re-enables a deactivated code, only while its period has not ended. */
    @Transactional
    public PromoView activate(UUID id) {
        if (lock(id).active()) {
            return promos.view(id);
        }
        if (repository.activate(id) == 0) {
            throw PromoDefinitionRules.unprocessable("promo_expired", "The promo period has ended; edit the dates before activating");
        }
        return promos.view(id);
    }
}
