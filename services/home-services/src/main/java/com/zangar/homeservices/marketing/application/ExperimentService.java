package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.ObjectMapper;
import com.zangar.homeservices.marketing.application.ExperimentModels.ExperimentView;
import com.zangar.homeservices.marketing.domain.ExperimentRules;
import com.zangar.homeservices.marketing.domain.ExperimentRules.Results;
import com.zangar.homeservices.marketing.domain.ExperimentRules.Variant;
import com.zangar.homeservices.marketing.infrastructure.CampaignRepository;
import com.zangar.homeservices.marketing.infrastructure.ExperimentRepository;

/**
 * A/B experiments. A subject is assigned once, deterministically, so the same customer always sees the same variant.
 * Results are advisory and nothing is ever applied automatically (see {@link ExperimentRules}).
 */
@Service
public class ExperimentService {
    private final ExperimentRepository repository;
    private final CampaignRepository campaigns;
    private final ObjectMapper json;

    ExperimentService(ExperimentRepository repository, CampaignRepository campaigns, ObjectMapper json) {
        this.repository = repository;
        this.campaigns = campaigns;
        this.json = json;
    }

    @Transactional
    public ExperimentView create(String actor, String key, String name, UUID campaignId, List<Variant> variants, Integer minSample) {
        ExperimentRules.validateDefinition(key, name);
        ExperimentRules.validateVariants(variants);
        int min = ExperimentRules.minSample(minSample);
        if (campaignId != null && !campaigns.exists(campaignId)) {
            throw ExperimentRules.invalid("Unknown campaign");
        }
        if (repository.keyExists(key)) {
            throw new ApiException(HttpStatus.CONFLICT, "experiment_exists", "An experiment with this key exists");
        }
        UUID id = UUID.randomUUID();
        String variantsJson;
        try {
            variantsJson = json.writeValueAsString(variants);
        } catch (RuntimeException e) {
            throw ExperimentRules.invalid("variants are not serializable");
        }
        repository.insert(id, key, name.strip(), campaignId, variantsJson, min, actor);
        return get(id);
    }

    @Transactional(readOnly = true)
    public List<ExperimentView> list() {
        return repository.ids().stream().map(this::get).toList();
    }

    @Transactional(readOnly = true)
    public ExperimentView get(UUID id) {
        return repository.find(id).orElseThrow(ExperimentService::notFound);
    }

    @Transactional
    public ExperimentView start(UUID id) {
        int n = repository.start(id);
        if (n == 0) { get(id); throw new ApiException(HttpStatus.CONFLICT, "invalid_transition", "Only a draft experiment can be started"); }
        return get(id);
    }

    @Transactional
    public ExperimentView stop(UUID id) {
        int n = repository.stop(id);
        if (n == 0) { get(id); throw new ApiException(HttpStatus.CONFLICT, "invalid_transition", "Only a running experiment can be stopped"); }
        return get(id);
    }

    /** The stored variant for this subject, assigning on first call. A stopped or draft experiment still returns an existing assignment but never creates one. */
    @Transactional
    public String assign(String subject, String key) {
        var row = repository.findByKey(key).orElseThrow(ExperimentService::notFound);
        UUID id = row.id();
        var existing = repository.assignedVariant(id, subject);
        if (existing.isPresent()) return existing.get();
        if (!"running".equals(row.status())) throw notFound();
        String variant = ExperimentRules.pick(repository.parseVariants(row.variants()), id, subject);
        repository.insertAssignment(id, subject, variant);
        return repository.assignedVariant(id, subject).orElseThrow();
    }

    @Transactional(readOnly = true)
    public Results results(UUID id) {
        ExperimentView e = get(id);
        var counts = repository.conversionCounts(id, e.stoppedAt() == null ? null : OffsetDateTime.parse(e.stoppedAt()));
        return ExperimentRules.analyze(id, e.key(), e.status(), e.minSample(), e.variants(), counts);
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "experiment_not_found", "Experiment not found");
    }
}
