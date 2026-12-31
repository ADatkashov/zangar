package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.util.Arrays;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.AutomationModels.AutomationDetail;
import com.zangar.homeservices.marketing.application.AutomationModels.AutomationList;
import com.zangar.homeservices.marketing.application.AutomationModels.AutomationView;
import com.zangar.homeservices.marketing.application.AutomationModels.Definition;
import com.zangar.homeservices.marketing.application.AutomationModels.Preview;
import com.zangar.homeservices.marketing.application.AutomationModels.TriggerView;
import com.zangar.homeservices.marketing.application.AutomationModels.VersionView;
import com.zangar.homeservices.marketing.domain.AutomationTrigger;
import com.zangar.homeservices.marketing.infrastructure.AutomationRepository;
import com.zangar.homeservices.marketing.infrastructure.AutomationTriggerRepository;
import com.zangar.homeservices.marketing.infrastructure.AutomationTriggerRepository.Query;

/** Scenario definitions and lifecycle: draft, publish, enable, disable, emergency stop, and counts-only preview. */
@Service
public class AutomationService {
    public static final String FLAG = "marketing.automation";

    private final AutomationRepository repository;
    private final AutomationTriggerRepository triggers;
    private final MarketingPushService push;
    private final MarketingFlags flags;
    private final Clock clock;
    private final boolean fourEyes;

    AutomationService(AutomationRepository repository, AutomationTriggerRepository triggers, MarketingPushService push, MarketingFlags flags,
                      Clock clock, @Value("${zangar.marketing.four-eyes:false}") boolean fourEyes) {
        this.repository = repository;
        this.triggers = triggers;
        this.push = push;
        this.flags = flags;
        this.clock = clock;
        this.fourEyes = fourEyes;
    }

    public List<TriggerView> triggers() {
        return Arrays.stream(AutomationTrigger.values()).map(t -> new TriggerView(t.code(), t.subject().name().toLowerCase(java.util.Locale.ROOT),
                t.description(), t.available(), t.unavailableReason(), AutomationDefinitions.actionType(t))).toList();
    }

    public AutomationList list() {
        return new AutomationList(repository.emergencyStop(), repository.list());
    }

    public AutomationDetail detail(UUID id) {
        return new AutomationDetail(view(id), repository.versions(id));
    }

    @Transactional
    public AutomationDetail create(String actor, String name, Definition definition) {
        AutomationDefinitions.query(definition, now());
        UUID id = UUID.randomUUID();
        repository.insert(id, name.strip(), actor);
        repository.saveDraft(id, definition, actor);
        return detail(id);
    }

    @Transactional
    public AutomationDetail saveDraft(String actor, UUID id, Definition definition) {
        lock(id);
        AutomationDefinitions.query(definition, now());
        repository.saveDraft(id, definition, actor);
        return detail(id);
    }

    @Transactional
    public AutomationDetail publish(String actor, UUID id) {
        lock(id);
        Integer draft = view(id).draftVersion();
        if (draft == null) throw conflict("There is no draft to publish");
        VersionView version = repository.version(id, draft).orElseThrow();
        if (fourEyes && version.createdBy().equals(actor)) throw conflict("The author of a draft cannot publish it");
        AutomationDefinitions.query(version.definition(), now());
        var action = version.definition().action();
        if (action.campaignId() != null) {
            // Publishing validated the trigger, and an account trigger is the only kind with a push action.
            var audience = AutomationTrigger.of(version.definition().trigger()).orElseThrow().subject().audience().orElseThrow();
            push.requireAutomationCampaign(action.campaignId(), audience);
        }
        repository.publish(id, draft, actor);
        return detail(id);
    }

    @Transactional
    public AutomationView enable(UUID id) {
        flags.require(FLAG);
        lock(id);
        if (view(id).publishedVersion() == null) throw conflict("Publish a version first");
        repository.setEnabled(id, true);
        return view(id);
    }

    /** Never behind the flag: stopping must always work. */
    @Transactional
    public AutomationView disable(UUID id) {
        lock(id);
        repository.setEnabled(id, false);
        return view(id);
    }

    @Transactional
    public AutomationList emergencyStop(String actor, boolean stop) {
        repository.setEmergencyStop(stop, actor);
        return list();
    }

    /** What the definition would reach now. Reads only. */
    public Preview preview(Definition definition) {
        return preview(null, definition);
    }

    /** Dry run of the draft, or of the published version when there is no draft. */
    public Preview dryRun(UUID id) {
        AutomationView a = view(id);
        Integer version = a.draftVersion() != null ? a.draftVersion() : a.publishedVersion();
        return preview(id, repository.version(id, version).orElseThrow().definition());
    }

    private Preview preview(UUID id, Definition definition) {
        Query q = AutomationDefinitions.query(definition, now());
        var counts = triggers.count(q, id);
        String action = AutomationDefinitions.actionType(q.trigger());
        boolean people = q.trigger().subject().audience().isPresent();
        int min = people ? SegmentService.MIN_COHORT : 0;
        if (counts.matched() < min) return new Preview(null, null, null, true, min, action);
        return new Preview(counts.matched(), hide(counts.alreadyEnrolled(), counts.matched(), min),
                people ? hide(counts.pushConsented(), counts.matched(), min) : null, false, min, action);
    }

    /** Withheld when the part, or the rest of the matched group, describes fewer than {@code min} people. */
    private static Long hide(long n, long matched, int min) {
        long rest = matched - n;
        return (n > 0 && n < min) || (rest > 0 && rest < min) ? null : n;
    }

    private OffsetDateTime now() {
        return OffsetDateTime.now(clock);
    }

    public AutomationView view(UUID id) {
        return repository.find(id).orElseThrow(AutomationService::notFound);
    }

    private void lock(UUID id) {
        if (!repository.lock(id)) throw notFound();
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "automation_not_found", "Automation not found");
    }

    private static ApiException conflict(String message) {
        return new ApiException(HttpStatus.CONFLICT, "invalid_state", message);
    }
}
