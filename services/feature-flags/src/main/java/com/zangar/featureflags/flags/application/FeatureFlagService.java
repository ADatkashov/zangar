package com.zangar.featureflags.flags.application;

import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.featureflags.flags.domain.FlagKey;
import com.zangar.featureflags.flags.domain.FlagState;
import com.zangar.featureflags.flags.domain.FlagView;
import com.zangar.featureflags.flags.infrastructure.FeatureFlagRepository;
import com.zangar.featureflags.web.ApiException;

/** Flag evaluation (fail closed: an unknown key is off) and audited control toggles. */
@Service
public class FeatureFlagService {
    private final FeatureFlagRepository flags;

    FeatureFlagService(FeatureFlagRepository flags) {
        this.flags = flags;
    }

    public FlagState evaluate(String key) {
        return new FlagState(key, flags.enabled(key).orElse(false));
    }

    public List<FlagView> list() {
        return flags.list();
    }

    @Transactional
    public FlagView setEnabled(String key, boolean enabled, String actorSubject) {
        if (!FlagKey.isValid(key)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid feature flag key");
        }
        Boolean previous = flags.enabled(key).orElse(null);
        FlagView view = flags.upsert(key, enabled, actorSubject);
        flags.insertAudit(key, enabled, previous, actorSubject);
        return view;
    }
}
