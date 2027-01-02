package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import com.zangar.homeservices.marketing.application.SegmentModels.AudienceCount;
import com.zangar.homeservices.marketing.application.SegmentModels.Estimate;
import com.zangar.homeservices.marketing.application.SegmentModels.SegmentView;
import com.zangar.homeservices.marketing.domain.Audience;
import com.zangar.homeservices.marketing.domain.SegmentRule;
import com.zangar.homeservices.marketing.infrastructure.SegmentRepository;

/**
 * Audience segments computed from real data on demand. Control sees only counts, and a count below
 * {@link #MIN_COHORT} is hidden (k-anonymity), so a narrow rule cannot be used to single out a person.
 */
@Service
public class SegmentService {
    static final int MIN_COHORT = 10;

    private final SegmentRepository repository;

    SegmentService(SegmentRepository repository) {
        this.repository = repository;
    }

    @Transactional
    public SegmentView create(String actor, Audience audience, String name, JsonNode rule) {
        compileOrReject(audience, rule);
        UUID id = UUID.randomUUID();
        repository.insert(id, audience, name.strip(), rule.toString(), actor);
        return view(id);
    }

    public SegmentView view(UUID id) {
        return repository.find(id).orElseThrow(SegmentService::notFound);
    }

    public List<SegmentView> list() {
        return repository.list();
    }

    @Transactional
    public SegmentView deactivate(UUID id) {
        if (repository.deactivate(id) == 0) throw notFound();
        return view(id);
    }

    @Transactional(readOnly = true)
    public Estimate estimate(UUID id) {
        SegmentView s = view(id);
        return estimateRule(id, s.audience(), s.rule());
    }

    /** Estimate of an unsaved rule, for the editor. */
    @Transactional(readOnly = true)
    public Estimate preview(Audience audience, JsonNode rule) {
        return estimateRule(null, audience, rule);
    }

    /** Counts of every audience as a whole; a group below {@link #MIN_COHORT} is withheld. */
    @Transactional(readOnly = true)
    public List<AudienceCount> audiences() {
        SegmentRule.Compiled all = new SegmentRule.Compiled("TRUE", Map.of());
        return Arrays.stream(Audience.values()).map(a -> {
            long people = repository.size(a, all);
            if (people < MIN_COHORT) return new AudienceCount(a, null, null, null, MIN_COHORT);
            return new AudienceCount(a, people, shown(repository.pushReachable(a, all)), shown(repository.withDevice(a, all)), MIN_COHORT);
        }).toList();
    }

    private static Long shown(long n) {
        return n < MIN_COHORT ? null : n;
    }

    private Estimate estimateRule(UUID id, Audience audience, JsonNode rule) {
        SegmentRule.Compiled c = compileOrReject(audience, rule);
        long size = repository.size(audience, c);
        long reachable = repository.pushReachable(audience, c);
        if (size < MIN_COHORT) return new Estimate(id, null, null, true, MIN_COHORT);
        return new Estimate(id, size, shown(reachable), false, MIN_COHORT);
    }

    /** Server-internal: subjects of a segment who consented to push as its audience. Never exposed through an endpoint. */
    List<String> pushAudience(UUID id, int limit, UUID excludeHandledInCampaign) {
        SegmentView s = view(id);
        if (!s.active()) return List.of();
        return repository.pushAudience(s.audience(), compileOrReject(s.audience(), s.rule()), limit, excludeHandledInCampaign);
    }

    private static SegmentRule.Compiled compileOrReject(Audience audience, JsonNode rule) {
        try {
            return SegmentRule.compile(audience, rule);
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_segment_rule", e.getMessage());
        }
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "segment_not_found", "Segment not found");
    }
}
