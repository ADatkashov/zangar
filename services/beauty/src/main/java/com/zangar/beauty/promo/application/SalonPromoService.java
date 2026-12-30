package com.zangar.beauty.promo.application;

import com.zangar.beauty.promo.domain.PromoCodeView;
import com.zangar.beauty.promo.domain.PromoDefinition;
import com.zangar.beauty.promo.infrastructure.PromoCodeRepository;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A salon's own promo codes: the salon funds every discount. */
@Service
public class SalonPromoService {
    private final PromoCodeRepository codes;
    private final PromoSwitch feature;
    private final Clock clock;

    SalonPromoService(PromoCodeRepository codes, PromoSwitch feature, Clock clock) {
        this.codes = codes;
        this.feature = feature;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<PromoCodeView> list(UUID partnerId) {
        return codes.list(partnerId);
    }

    public record Draft(String code, String kind, long value, String audienceRule, Long minOrderTenge,
                        Long maxDiscountTenge, OffsetDateTime startsAt, OffsetDateTime endsAt, Integer totalLimit,
                        Integer perUserLimit, Long budgetTenge, String funding) {}

    @Transactional
    public PromoCodeView create(String authorization, UUID partnerId, String actor, Draft draft) {
        feature.require(authorization);
        PromoDefinition definition = PromoDefinition.checked(draft.code(), draft.kind(), draft.value(),
                draft.audienceRule(), draft.minOrderTenge(), draft.maxDiscountTenge(), draft.startsAt(), draft.endsAt(),
                draft.totalLimit(), draft.perUserLimit(), draft.budgetTenge(), draft.funding(), OffsetDateTime.now(clock));
        UUID id = UUID.randomUUID();
        try {
            codes.insert(id, partnerId, definition, actor);
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "promo_code_exists", "This salon already has this code");
        }
        return required(partnerId, id);
    }

    /** Stops new use; reservations already made stay honoured. */
    @Transactional
    public PromoCodeView deactivate(UUID partnerId, UUID id) {
        codes.deactivate(partnerId, id);
        return required(partnerId, id);
    }

    private PromoCodeView required(UUID partnerId, UUID id) {
        return codes.find(partnerId, id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "promo_not_found", "Promo code not found"));
    }
}
