package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.marketing.ai.domain.AgentCatalog;
import com.zangar.homeservices.marketing.application.ContentModels.ContentEvent;
import com.zangar.homeservices.marketing.application.ContentModels.ContentFilter;
import com.zangar.homeservices.marketing.application.ContentModels.ContentInput;
import com.zangar.homeservices.marketing.application.ContentModels.ContentItem;
import com.zangar.homeservices.marketing.application.ContentModels.ContentVersion;
import com.zangar.homeservices.marketing.application.SpendGate;
import com.zangar.homeservices.marketing.domain.ContentRules;
import com.zangar.homeservices.marketing.domain.ContentRules.Action;
import com.zangar.homeservices.marketing.infrastructure.CampaignRepository;
import com.zangar.homeservices.marketing.infrastructure.ContentRepository;
import com.zangar.homeservices.marketing.infrastructure.PartnerLeadRepository;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import java.time.Clock;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The internal content library: write, review, approve by another person, put on the calendar. Nothing is published or sent:
 * there is no provider behind it. Every change locks the item, adds a history row and an audit record in one transaction.
 */
@Service
public class ContentLibraryService {
    private static final int MAX_PAGE = 100;

    private final ContentRepository repository;
    private final CampaignRepository campaigns;
    private final PartnerLeadRepository cities;
    private final SpendGate stop;
    private final MarketingAuditService audit;
    private final Clock clock;

    ContentLibraryService(ContentRepository repository, CampaignRepository campaigns, PartnerLeadRepository cities, SpendGate stop,
                          MarketingAuditService audit, Clock clock) {
        this.repository = repository;
        this.campaigns = campaigns;
        this.cities = cities;
        this.stop = stop;
        this.audit = audit;
        this.clock = clock;
    }

    public ControlPage<ContentItem> page(ContentFilter filter, int limit, int offset) {
        ControlQuery.page(limit, offset, MAX_PAGE);
        return repository.page(filter, limit, offset);
    }

    public ContentItem get(UUID id) {
        return repository.find(id).orElseThrow(ContentLibraryService::notFound);
    }

    public ControlPage<ContentVersion> versions(UUID id, int limit, int offset) {
        ControlQuery.page(limit, offset, MAX_PAGE);
        get(id);
        return repository.versions(id, limit, offset);
    }

    public ControlPage<ContentEvent> history(UUID id, int limit, int offset) {
        ControlQuery.page(limit, offset, MAX_PAGE);
        get(id);
        return repository.events(id, limit, offset);
    }

    @Transactional
    public ContentItem create(Jwt actor, String type, ContentInput in) {
        return create(actor, type, in, null);
    }

    /** {@code sourceTaskId}: the approved agent task the text started from, or null. */
    @Transactional
    public ContentItem create(Jwt actor, String type, ContentInput in, UUID sourceTaskId) {
        requireHuman(actor);
        check(type, in);
        UUID id = UUID.randomUUID();
        repository.insertItem(id, type, sourceTaskId, actor.getSubject());
        repository.insertVersion(id, 1, in, actor.getSubject());
        repository.event(id, "create", null, "draft", 1, null, actor.getSubject());
        audit.record(actor, "marketing.content.create", id);
        return get(id);
    }

    @Transactional
    public ContentItem edit(Jwt actor, UUID id, int expectedVersion, ContentInput in) {
        requireHuman(actor);
        ContentItem item = locked(id, expectedVersion);
        String to = ContentRules.next(item.status(), Action.EDIT);
        check(item.type(), in);
        int version = item.version() + 1;
        repository.insertVersion(id, version, in, actor.getSubject());
        repository.newVersion(id, version);
        return record(actor, item, Action.EDIT, to, version, null);
    }

    @Transactional
    public ContentItem submit(Jwt actor, UUID id, int version) {
        requireHuman(actor);
        ContentItem item = locked(id, version);
        String to = ContentRules.next(item.status(), Action.SUBMIT);
        if (!item.variants().complete()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "languages_required", "Review needs the RU, KK and EN texts");
        }
        repository.submit(id, actor.getSubject());
        return record(actor, item, Action.SUBMIT, to, version, null);
    }

    /** {@code action}: APPROVE or REJECT of exactly the version the reviewer has read. */
    @Transactional
    public ContentItem decide(Jwt actor, UUID id, int version, Action action, String note) {
        requireHuman(actor);
        ContentItem item = locked(id, version);
        String to = ContentRules.next(item.status(), action);
        if (action == Action.APPROVE && repository.isAuthor(id, actor.getSubject())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "self_approval", "Authors cannot approve their own item");
        }
        repository.decide(id, to, actor.getSubject(), note);
        return record(actor, item, action, to, version, note);
    }

    /** A date on the internal calendar; nothing happens on that day by itself. */
    @Transactional
    public ContentItem schedule(Jwt actor, UUID id, int version, LocalDate date) {
        requireHuman(actor);
        ContentItem item = locked(id, version);
        String to = ContentRules.next(item.status(), Action.SCHEDULE);
        if (stop.emergencyStopped()) {
            throw new ApiException(HttpStatus.CONFLICT, "emergency_stop", "The marketing emergency stop is engaged");
        }
        if (date.isBefore(LocalDate.now(clock.withZone(WireTime.ZONE)))) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "date_in_past", "The date has passed");
        }
        repository.move(id, to, date);
        return record(actor, item, Action.SCHEDULE, to, version, date.toString());
    }

    /** {@code action}: UNSCHEDULE or ARCHIVE. */
    @Transactional
    public ContentItem withdraw(Jwt actor, UUID id, Action action) {
        requireHuman(actor);
        repository.lock(id);
        ContentItem item = get(id);
        String to = ContentRules.next(item.status(), action);
        repository.move(id, to, null);
        return record(actor, item, action, to, item.version(), null);
    }

    private ContentItem record(Jwt actor, ContentItem before, Action action, String to, int version, String note) {
        String code = action.name().toLowerCase(java.util.Locale.ROOT);
        repository.event(before.id(), code, before.status(), to, version, note, actor.getSubject());
        audit.record(actor, "marketing.content." + code, before.id());
        return get(before.id());
    }

    private ContentItem locked(UUID id, int version) {
        repository.lock(id);
        ContentItem item = get(id);
        if (item.version() != version) {
            throw new ApiException(HttpStatus.CONFLICT, "version_conflict", "The item changed, reload it");
        }
        return item;
    }

    private void check(String type, ContentInput in) {
        ContentRules.validate(type, in.variants().present());
        if (!in.cities().stream().allMatch(cities::cityExists)) throw unknown("unknown_city");
        if (in.campaignId() != null && !campaigns.exists(in.campaignId())) throw unknown("unknown_campaign");
    }

    /** No agent writes, reviews or approves library items, whatever permissions its subject were given. */
    private static void requireHuman(Jwt actor) {
        if (actor.getSubject().startsWith(AgentCatalog.PRINCIPAL_PREFIX)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "agent_not_permitted", "Agents cannot change library items");
        }
    }

    private static ApiException unknown(String code) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, "Unknown link target");
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "content_not_found", "Content item not found");
    }
}
