package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.util.List;
import org.springframework.core.env.Environment;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import com.zangar.homeservices.marketing.domain.MarketingFeatures;
import com.zangar.homeservices.marketing.domain.MarketingFeatures.Flag;
import com.zangar.homeservices.marketing.infrastructure.FeatureFlagRepository;

/** Backend feature flags of the marketing domain. A missing or false row means OFF (fail closed). */
@Component
public class MarketingFlags {
    private final FeatureFlagRepository repository;
    /** Only the offline mock AI provider exists, so under the prod profile the AI assistant stays off whatever is stored. */
    private final boolean prod;

    MarketingFlags(FeatureFlagRepository repository, Environment env) {
        this.repository = repository;
        this.prod = env.matchesProfiles("prod");
    }

    public boolean enabled(String key) {
        if (prod && "marketing.ai".equals(key)) return false;
        return repository.enabled(key).orElse(false);
    }

    /** Throws 404 (the feature does not exist for the caller) when the flag is off. */
    public void require(String key) {
        if (!enabled(key)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "feature_disabled", "This feature is not enabled");
        }
    }

    public List<Flag> list() {
        return repository.list();
    }

    public Flag set(String key, boolean enabled, String actor) {
        if (!MarketingFeatures.KNOWN.contains(key)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "flag_not_found", "Unknown flag");
        }
        repository.upsert(key, enabled, actor);
        return list().stream().filter(f -> f.key().equals(key)).findFirst().orElseThrow();
    }
}
