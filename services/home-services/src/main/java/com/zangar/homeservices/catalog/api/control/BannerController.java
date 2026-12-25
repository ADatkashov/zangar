package com.zangar.homeservices.catalog.api.control;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/**
 * Control CRUD for Home banners (slots 083-084). The banner image itself keeps the
 * existing two-step upload in {@link CatalogImageController}; this controller owns
 * the texts, the typed action, ordering, city targeting and visibility.
 */
@RestController
@RequestMapping("/api/v1")
class BannerController {

    record BannerView(UUID id, String titleRu, String titleKk, String titleEn,
                      String subtitleRu, String subtitleKk, String subtitleEn,
                      String ctaRu, String ctaKk, String ctaEn,
                      String actionType, UUID actionTarget, boolean hasImage,
                      int sortOrder, boolean active, String cities, String createdAt,
                      String startsAt, String endsAt, UUID campaignId, String imageUrl) {}

    record BannerInput(
            @NotBlank @Size(max = 120) String titleRu,
            @NotBlank @Size(max = 120) String titleKk,
            @NotBlank @Size(max = 120) String titleEn,
            @Size(max = 240) String subtitleRu,
            @Size(max = 240) String subtitleKk,
            @Size(max = 240) String subtitleEn,
            @NotBlank @Size(max = 40) String ctaRu,
            @NotBlank @Size(max = 40) String ctaKk,
            @NotBlank @Size(max = 40) String ctaEn,
            @NotBlank @Pattern(regexp = "catalog|category|service") String actionType,
            UUID actionTarget,
            Integer sortOrder,
            Boolean active,
            List<@Pattern(regexp = "^[a-z][a-z-]{1,39}$") String> cities,
            OffsetDateTime startsAt,
            OffsetDateTime endsAt,
            UUID campaignId) {
        BannerInput {
            subtitleRu = subtitleRu == null ? "" : subtitleRu;
            subtitleKk = subtitleKk == null ? "" : subtitleKk;
            subtitleEn = subtitleEn == null ? "" : subtitleEn;
            sortOrder = sortOrder == null ? 100 : sortOrder;
            active = active == null || active;
        }

        void validateWindow() {
            if (startsAt != null && endsAt != null && !endsAt.isAfter(startsAt)) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The banner period is invalid");
            }
        }

        void validateAction() {
            if ("catalog".equals(actionType) != (actionTarget == null)) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_action",
                        "Catalog banners carry no target; category/service banners require one");
            }
        }
    }

    private static final String COLUMNS = """
            id, title_ru, title_kk, title_en, subtitle_ru, subtitle_kk, subtitle_en,
            cta_ru, cta_kk, cta_en, action_type, action_target, image_key IS NOT NULL,
            sort_order, active, array_to_string(cities, ','), created_at, starts_at, ends_at, campaign_id, image_key""";

    private static final Logger log = LoggerFactory.getLogger(BannerController.class);

    private final JdbcClient jdbc;
    private final PhotoStorage storage;

    BannerController(JdbcClient jdbc, PhotoStorage storage) {
        this.jdbc = jdbc;
        this.storage = storage;
    }

    /** A short-lived read URL of the stored image; null when there is none or storage is not enabled, never a made-up URL. */
    private String imageUrl(String key) {
        if (key == null) return null;
        try {
            return storage.viewUrl(key).url();
        } catch (ApiException e) {
            log.info("banner image unavailable: {}", e.getMessage());
            return null;
        }
    }

    private static String iso(OffsetDateTime t) {
        return t == null ? null : t.toString();
    }

    /** A linked campaign must exist and use the in-app banner channel; otherwise the banner could never be attributed or shown correctly. */
    private void checkCampaign(UUID campaignId) {
        if (campaignId == null) return;
        String channel = jdbc.sql("SELECT channel FROM mkt_campaign WHERE id = :id").param("id", campaignId).query(String.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "campaign_not_found", "The linked campaign does not exist"));
        if (!"in_app_banner".equals(channel)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "campaign_channel_mismatch", "Only an in-app banner campaign can be linked to a banner");
        }
    }

    private BannerView row(java.sql.ResultSet rs) throws java.sql.SQLException {
        OffsetDateTime created = rs.getObject("created_at", OffsetDateTime.class);
        return new BannerView(rs.getObject("id", UUID.class), rs.getString("title_ru"), rs.getString("title_kk"),
                rs.getString("title_en"), rs.getString("subtitle_ru"), rs.getString("subtitle_kk"),
                rs.getString("subtitle_en"), rs.getString("cta_ru"), rs.getString("cta_kk"), rs.getString("cta_en"),
                rs.getString("action_type"), rs.getObject("action_target", UUID.class), rs.getBoolean(13),
                rs.getInt("sort_order"), rs.getBoolean("active"), rs.getString(16),
                created == null ? null : created.toString(), iso(rs.getObject("starts_at", OffsetDateTime.class)),
                iso(rs.getObject("ends_at", OffsetDateTime.class)), rs.getObject("campaign_id", UUID.class),
                imageUrl(rs.getString("image_key")));
    }

    @GetMapping("/control/banners")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<BannerView> list() {
        return jdbc.sql("SELECT " + COLUMNS + " FROM home_banner ORDER BY sort_order, created_at, id LIMIT 500")
                .query((rs, n) -> row(rs)).list();
    }

    @PostMapping("/control/banners")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    BannerView create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody BannerInput in) {
        in.validateAction();
        in.validateWindow();
        checkCampaign(in.campaignId());
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                        INSERT INTO home_banner (id, title_ru, title_kk, title_en, subtitle_ru, subtitle_kk, subtitle_en,
                                                 cta_ru, cta_kk, cta_en, action_type, action_target, sort_order, active, cities,
                                                 starts_at, ends_at, campaign_id)
                        VALUES (:id, :tru, :tkk, :ten, :sru, :skk, :sen, :cru, :ckk, :cen, :at, :target, :sort, :active,
                                string_to_array(:cities, ','), :starts, :ends, :campaign)
                        """)
                .param("id", id)
                .param("tru", in.titleRu().strip()).param("tkk", in.titleKk().strip()).param("ten", in.titleEn().strip())
                .param("sru", in.subtitleRu()).param("skk", in.subtitleKk()).param("sen", in.subtitleEn())
                .param("cru", in.ctaRu().strip()).param("ckk", in.ctaKk().strip()).param("cen", in.ctaEn().strip())
                .param("at", in.actionType()).param("target", in.actionTarget())
                .param("sort", in.sortOrder()).param("active", in.active())
                .param("cities", in.cities() == null || in.cities().isEmpty() ? null : String.join(",", in.cities()))
                .param("starts", in.startsAt()).param("ends", in.endsAt()).param("campaign", in.campaignId())
                .update();
        ControlAudit.record(jdbc, actor, "banner.create", id);
        return one(id);
    }

    @PutMapping("/control/banners/{id}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    BannerView update(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody BannerInput in) {
        in.validateAction();
        in.validateWindow();
        checkCampaign(in.campaignId());
        int updated = jdbc.sql("""
                        UPDATE home_banner SET title_ru = :tru, title_kk = :tkk, title_en = :ten,
                                               subtitle_ru = :sru, subtitle_kk = :skk, subtitle_en = :sen,
                                               cta_ru = :cru, cta_kk = :ckk, cta_en = :cen,
                                               action_type = :at, action_target = :target,
                                               sort_order = :sort, active = :active, cities = string_to_array(:cities, ','),
                                               starts_at = :starts, ends_at = :ends, campaign_id = :campaign
                        WHERE id = :id
                        """)
                .param("id", id)
                .param("tru", in.titleRu().strip()).param("tkk", in.titleKk().strip()).param("ten", in.titleEn().strip())
                .param("sru", in.subtitleRu()).param("skk", in.subtitleKk()).param("sen", in.subtitleEn())
                .param("cru", in.ctaRu().strip()).param("ckk", in.ctaKk().strip()).param("cen", in.ctaEn().strip())
                .param("at", in.actionType()).param("target", in.actionTarget())
                .param("sort", in.sortOrder()).param("active", in.active())
                .param("cities", in.cities() == null || in.cities().isEmpty() ? null : String.join(",", in.cities()))
                .param("starts", in.startsAt()).param("ends", in.endsAt()).param("campaign", in.campaignId())
                .update();
        if (updated == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "banner_not_found", "Banner not found");
        }
        ControlAudit.record(jdbc, actor, "banner.update", id);
        return one(id);
    }

    private BannerView one(UUID id) {
        return jdbc.sql("SELECT " + COLUMNS + " FROM home_banner WHERE id = :id")
                .param("id", id)
                .query((rs, n) -> row(rs)).single();
    }
}
