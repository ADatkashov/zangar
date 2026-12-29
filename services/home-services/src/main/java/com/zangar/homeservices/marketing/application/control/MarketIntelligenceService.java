package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.marketing.application.MarketModels.Competitor;
import com.zangar.homeservices.marketing.application.MarketModels.CompetitorInput;
import com.zangar.homeservices.marketing.application.MarketModels.MarketReport;
import com.zangar.homeservices.marketing.application.MarketModels.Observation;
import com.zangar.homeservices.marketing.application.MarketModels.ObservationFilter;
import com.zangar.homeservices.marketing.application.MarketModels.ObservationInput;
import com.zangar.homeservices.marketing.domain.MarketObservationRules;
import com.zangar.homeservices.marketing.infrastructure.MarketIntelRepository;
import com.zangar.homeservices.marketing.infrastructure.PartnerLeadRepository;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Competitor catalogue and sourced market observations. Nothing is seeded or generated here. */
@Service
public class MarketIntelligenceService {
    private static final int REPORT_LIMIT = 200;

    private final MarketIntelRepository repository;
    private final PartnerLeadRepository cities;
    private final MarketingAuditService audit;
    private final Clock clock;

    MarketIntelligenceService(MarketIntelRepository repository, PartnerLeadRepository cities, MarketingAuditService audit,
            Clock clock) {
        this.clock = clock;
        this.repository = repository;
        this.cities = cities;
        this.audit = audit;
    }

    public List<Competitor> competitors() {
        return repository.competitors();
    }

    @Transactional
    public Competitor createCompetitor(Jwt actor, CompetitorInput in) {
        check(in, null);
        UUID id = repository.insertCompetitor(in, actor.getSubject());
        audit.record(actor, "marketing.competitor.create", id);
        return competitor(id);
    }

    @Transactional
    public Competitor updateCompetitor(Jwt actor, UUID id, CompetitorInput in) {
        competitor(id);
        check(in, id);
        repository.updateCompetitor(id, in);
        audit.record(actor, "marketing.competitor.update", id);
        return competitor(id);
    }

    public ControlPage<Observation> page(ObservationFilter filter, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        return repository.page(filter, limit, offset);
    }

    @Transactional
    public Observation create(Jwt actor, ObservationInput in) {
        check(in);
        UUID id = repository.insertObservation(in, actor.getSubject());
        audit.record(actor, "marketing.observation.create", id);
        return observation(id);
    }

    @Transactional
    public Observation update(Jwt actor, UUID id, ObservationInput in) {
        if (observation(id).archived()) {
            throw new ApiException(HttpStatus.CONFLICT, "observation_archived", "The observation is archived");
        }
        check(in);
        repository.updateObservation(id, in, actor.getSubject());
        audit.record(actor, "marketing.observation.update", id);
        return observation(id);
    }

    @Transactional
    public Observation archive(Jwt actor, UUID id) {
        if (!observation(id).archived()) {
            repository.archive(id, actor.getSubject());
            audit.record(actor, "marketing.observation.archive", id);
        }
        return observation(id);
    }

    @Transactional(readOnly = true)
    public MarketReport report(LocalDate from, LocalDate to, String direction) {
        if (from.isAfter(to) || from.plusYears(5).isBefore(to)) throw ControlQuery.invalid("Invalid period");
        var counts = repository.counts(new ObservationFilter(null, null, null, direction, from, to, false));
        List<Observation> facts = ofKind(MarketObservationRules.FACT, from, to, direction);
        List<Observation> assumptions = ofKind("assumption", from, to, direction);
        List<Observation> recommendations = ofKind("recommendation", from, to, direction);
        long total = counts.stream().mapToLong(c -> c.count()).sum();
        boolean truncated = total > facts.size() + assumptions.size() + recommendations.size();
        return new MarketReport(from, to, total, counts, facts, assumptions, recommendations, truncated);
    }

    private List<Observation> ofKind(String kind, LocalDate from, LocalDate to, String direction) {
        return repository.list(new ObservationFilter(null, null, kind, direction, from, to, false), REPORT_LIMIT, 0);
    }

    private Competitor competitor(UUID id) {
        return repository.competitor(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "competitor_not_found", "Competitor not found"));
    }

    private Observation observation(UUID id) {
        return repository.observation(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "observation_not_found", "Observation not found"));
    }

    private void check(CompetitorInput in, UUID except) {
        if (in.websiteUrl() != null && !MarketObservationRules.isWebAddress(in.websiteUrl())) {
            throw invalid("invalid_source_url");
        }
        if (repository.competitorNameTaken(in.name(), except)) {
            throw new ApiException(HttpStatus.CONFLICT, "competitor_exists", "A competitor with this name exists");
        }
    }

    private void check(ObservationInput in) {
        String violation = MarketObservationRules.violation(in.category(), in.kind(), in.origin(), in.sourceUrl(),
                in.retrievedOn(), LocalDate.now(clock.withZone(WireTime.ZONE)));
        if (violation != null) throw invalid(violation);
        if (in.competitorId() != null && repository.competitor(in.competitorId()).isEmpty()) throw invalid("unknown_competitor");
        if (in.city() != null && !cities.cityExists(in.city())) throw invalid("unknown_city");
    }

    private static ApiException invalid(String code) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, "The entry does not meet the sourcing rules");
    }
}
