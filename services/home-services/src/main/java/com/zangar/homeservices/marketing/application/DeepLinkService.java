package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.application.DeepLinkModels.Counts;
import com.zangar.homeservices.marketing.application.DeepLinkModels.Link;
import com.zangar.homeservices.marketing.application.DeepLinkModels.LinkInput;
import com.zangar.homeservices.marketing.application.DeepLinkModels.LinkView;
import com.zangar.homeservices.marketing.application.DeepLinkModels.Links;
import com.zangar.homeservices.marketing.application.DeepLinkModels.Resolved;
import com.zangar.homeservices.marketing.application.control.MarketingAuditService;
import com.zangar.homeservices.marketing.infrastructure.DeepLinkRepository;
import com.zangar.homeservices.web.ApiException;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Set;
import java.util.regex.Pattern;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The deep link registry. Resolving and counting are public and work only while {@code marketing.deep_links} is on, the link is
 * active and not expired, and its vertical is enabled (so no link leads into a vertical that is switched off).
 */
@Service
public class DeepLinkService {
    static final String FLAG = "marketing.deep_links";
    private static final Set<String> NEEDS_REF = Set.of("category", "service", "promo");
    private static final int LIST_LIMIT = 200;
    private static final Pattern CODE = Pattern.compile("[a-z0-9][a-z0-9-]{2,39}");

    private final DeepLinkRepository links;
    private final MarketingFlags flags;
    private final MarketingAuditService audit;
    private final Clock clock;
    private final String baseUrl;

    DeepLinkService(DeepLinkRepository links, MarketingFlags flags, MarketingAuditService audit, Clock clock,
                    @Value("${zangar.marketing-links.base-url:}") String baseUrl) {
        this.links = links;
        this.flags = flags;
        this.audit = audit;
        this.clock = clock;
        this.baseUrl = baseUrl.strip().replaceAll("/+$", "");
    }

    @Transactional
    public LinkView create(Jwt actor, LinkInput in) {
        if (NEEDS_REF.contains(in.target()) != (in.targetRef() != null)) throw invalid("targetRef does not fit the target");
        if (links.verticalEnabled(in.vertical()).isEmpty()) throw invalid("Unknown vertical");
        if (in.city() != null && !links.cityExists(in.city())) throw invalid("Unknown city");
        if (in.campaignId() != null && !links.campaignExists(in.campaignId())) throw invalid("Unknown campaign");
        if (in.expiresAt() != null && !in.expiresAt().isAfter(OffsetDateTime.now(clock))) throw invalid("expiresAt is in the past");
        if (!links.insert(in, actor.getSubject())) {
            throw new ApiException(HttpStatus.CONFLICT, "code_taken", "A link with this code already exists");
        }
        audit.record(actor, "marketing.deep_link.create", in.code());
        return view(links.find(in.code()).orElseThrow(), new Counts(0, 0));
    }

    public Links list() {
        var counts = links.counts();
        return new Links(!baseUrl.isEmpty(), flags.enabled(FLAG), links.newest(LIST_LIMIT).stream()
                .map(l -> view(l, counts.getOrDefault(l.code(), new Counts(0, 0)))).toList());
    }

    @Transactional
    public void deactivate(Jwt actor, String code) {
        if (!links.deactivate(code)) throw notFound();
        audit.record(actor, "marketing.deep_link.deactivate", code);
    }

    public Resolved resolve(String code) {
        Link l = usable(code);
        return new Resolved(l.code(), l.target(), l.targetRef(), l.vertical(), l.city(), l.campaignId(), l.utm());
    }

    public void count(String code, String platform, String kind) {
        links.count(usable(code).code(), LocalDate.now(clock.withZone(ZoneOffset.UTC)), platform, kind);
    }

    private Link usable(String code) {
        if (!CODE.matcher(code).matches() || !flags.enabled(FLAG)) throw notFound();
        return links.find(code)
                .filter(Link::active)
                .filter(l -> l.expiresAt() == null || l.expiresAt().isAfter(OffsetDateTime.now(clock)))
                .filter(l -> links.verticalEnabled(l.vertical()).orElse(false))
                .orElseThrow(DeepLinkService::notFound);
    }

    private LinkView view(Link l, Counts counts) {
        String path = "/l/" + l.code();
        String url = null;
        if (!baseUrl.isEmpty()) {
            var utm = l.utm();
            url = baseUrl + path + "?utm_source=" + encode(utm.source()) + "&utm_medium=" + encode(utm.medium())
                    + (utm.campaign() == null ? "" : "&utm_campaign=" + encode(utm.campaign()))
                    + (utm.content() == null ? "" : "&utm_content=" + encode(utm.content()));
        }
        return new LinkView(l, path, url, counts);
    }

    private static String encode(String value) {
        return URLEncoder.encode(value, StandardCharsets.UTF_8);
    }

    private static ApiException invalid(String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", message);
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "link_not_found", "This link is not available");
    }
}
