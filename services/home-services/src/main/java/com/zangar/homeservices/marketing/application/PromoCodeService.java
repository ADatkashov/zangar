package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.PromoModels.PromoInput;
import com.zangar.homeservices.marketing.application.PromoModels.PromoView;
import com.zangar.homeservices.marketing.application.PromoModels.RedemptionView;
import com.zangar.homeservices.marketing.domain.MarketingFeatures;
import com.zangar.homeservices.marketing.domain.PromoDefinitionRules;
import com.zangar.homeservices.marketing.domain.PromoEligibility;
import com.zangar.homeservices.marketing.infrastructure.PromoCodeRepository;

/** Promo code definitions: creation, reading and deactivation. Used by Control and by referral rewards. */
@Service
public class PromoCodeService {
    private final PromoCodeRepository repository;

    private final MarketingFlags flags;

    PromoCodeService(PromoCodeRepository repository, MarketingFlags flags) {
        this.repository = repository;
        this.flags = flags;
    }

    @Transactional
    public PromoView create(String actor, PromoInput in) {
        String code = PromoEligibility.normalizeCode(in.code());
        String funding = PromoDefinitionRules.fundingCode(in.funding(), in.partnerId() != null);
        int share = PromoDefinitionRules.platformShareBps(funding, in.platformShareBps());
        if (share > 0 && !flags.enabled(MarketingFeatures.PLATFORM_FUNDING)) {
            throw PromoDefinitionRules.unprocessable("promo_funding_disabled", "Only discounts funded by the business are available");
        }
        PromoDefinitionRules.requirePeriod(in.startsAt(), in.endsAt());
        UUID id = UUID.randomUUID();
        try {
            repository.insert(id, code, in, funding, share, actor);
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "promo_code_exists", "This promo code already exists");
        } catch (DataIntegrityViolationException e) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_promo", "The promo parameters are invalid");
        }
        return view(id);
    }

    public PromoView view(UUID id) {
        return repository.find(id).orElseThrow(PromoCodeService::notFound);
    }

    /** {@code partnerId == null} lists every promo (Control); otherwise only that partner's own. */
    public List<PromoView> list(UUID partnerId) {
        return repository.list(partnerId);
    }

    /** Deactivation stops new reservations; existing reservations and history are untouched. {@code partnerId} scopes a partner. */
    @Transactional
    public PromoView deactivate(UUID id, UUID partnerId) {
        if (repository.deactivate(id, partnerId) == 0) {
            throw notFound();
        }
        return view(id);
    }

    public List<RedemptionView> redemptions(UUID promoId, UUID partnerId) {
        return repository.redemptions(promoId, partnerId);
    }

    static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "promo_not_found", "Promo code not found");
    }
}
