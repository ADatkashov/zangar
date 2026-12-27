package com.zangar.homeservices.catalog.application.control;

import com.zangar.homeservices.catalog.application.StorefrontChanged;
import com.zangar.homeservices.catalog.application.BannerViews.*;
import com.zangar.homeservices.catalog.application.CatalogImages;
import com.zangar.homeservices.catalog.infrastructure.BannerRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Home banners (slots 083-084): texts, typed action, ordering, city targeting and visibility. */
@Service
public class BannerService {
    private final ApplicationEventPublisher events;
    private final BannerRepository repo;
    private final CatalogImages images;
    private final ControlEventLog audit;

    BannerService(BannerRepository repo, CatalogImages images, ControlEventLog audit, ApplicationEventPublisher events) {
        this.events = events;
        this.repo = repo;
        this.images = images;
        this.audit = audit;
    }

    /** A linked campaign must exist and use the in-app banner channel; otherwise the banner could never be attributed or shown correctly. */
    private void checkCampaign(UUID campaignId) {
        if (campaignId == null) return;
        String channel = repo.campaignChannel(campaignId)
                .orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "campaign_not_found", "The linked campaign does not exist"));
        if (!"in_app_banner".equals(channel)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "campaign_channel_mismatch", "Only an in-app banner campaign can be linked to a banner");
        }
    }

    public List<BannerView> list() {
        return repo.list(images::url);
    }

    @Transactional
    public BannerView create(Jwt actor, BannerInput in) {
        events.publishEvent(new StorefrontChanged());
        in.validateAction();
        in.validateWindow();
        checkCampaign(in.campaignId());
        UUID id = UUID.randomUUID();
        repo.insert(id, in);
        audit.record(actor, "banner.create", id);
        return repo.one(id, images::url);
    }

    @Transactional
    public BannerView update(Jwt actor, UUID id, BannerInput in) {
        events.publishEvent(new StorefrontChanged());
        in.validateAction();
        in.validateWindow();
        checkCampaign(in.campaignId());
        if (repo.update(id, in) == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "banner_not_found", "Banner not found");
        }
        audit.record(actor, "banner.update", id);
        return repo.one(id, images::url);
    }
}
