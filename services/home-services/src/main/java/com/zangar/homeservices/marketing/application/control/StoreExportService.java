package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.marketing.application.ContentModels.ContentItem;
import com.zangar.homeservices.marketing.application.ContentModels.Variants;
import com.zangar.homeservices.marketing.application.StoreExportModels.Check;
import com.zangar.homeservices.marketing.application.StoreExportModels.Export;
import com.zangar.homeservices.marketing.application.StoreExportModels.Exported;
import com.zangar.homeservices.marketing.application.StoreExportModels.Skipped;
import com.zangar.homeservices.marketing.application.StoreExportModels.Texts;
import com.zangar.homeservices.marketing.domain.StoreMetadata;
import com.zangar.homeservices.marketing.domain.StoreMetadata.Claims;
import com.zangar.homeservices.marketing.domain.StoreMetadata.Problem;
import com.zangar.homeservices.marketing.domain.StoreMetadata.Target;
import com.zangar.homeservices.marketing.infrastructure.ContentRepository;
import com.zangar.homeservices.marketing.infrastructure.DeepLinkRepository;
import com.zangar.homeservices.web.ApiException;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Service;

/** Validates library texts for stores and landing pages and exports the approved ones. Nothing is published. */
@Service
public class StoreExportService {
    private final ContentRepository content;
    private final DeepLinkRepository verticals;
    private final ContentLibraryService library;
    private final Claims claims;

    StoreExportService(ContentRepository content, DeepLinkRepository verticals, ContentLibraryService library) {
        this.content = content;
        this.verticals = verticals;
        this.library = library;
        try (var in = new ClassPathResource("marketing/forbidden-claims.txt").getInputStream()) {
            claims = new Claims(new String(in.readAllBytes(), StandardCharsets.UTF_8).lines().toList());
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    /** Works on any status, so a draft can be fixed before review. */
    public Check check(UUID id, String targetName) {
        Target target = target(targetName);
        ContentItem item = library.get(id);
        if (!target.types().contains(item.type())) {
            throw new ApiException(org.springframework.http.HttpStatus.UNPROCESSABLE_ENTITY, "type_not_exportable",
                    "This content type has no " + target + " form");
        }
        List<Problem> problems = problems(target, item);
        return new Check(id, target.name(), problems.isEmpty(), problems);
    }

    /**
     * Approved and scheduled items. A city or vertical keeps the items that name it and the general ones that name none; an item
     * with a problem is listed as skipped instead.
     */
    public Export export(String targetName, String city, String vertical) {
        Target target = target(targetName);
        Boolean enabled = null;
        if (vertical != null) {
            enabled = verticals.verticalEnabled(vertical).orElseThrow(() -> invalid("Unknown vertical"));
        }
        if (city != null && !verticals.cityExists(city)) throw invalid("Unknown city");
        List<Exported> items = new ArrayList<>();
        List<Skipped> skipped = new ArrayList<>();
        for (ContentItem item : content.approved(target.types())) {
            if (!fits(item.cities(), city) || !fits(item.services(), vertical)) continue;
            List<Problem> problems = problems(target, item);
            if (!problems.isEmpty()) {
                skipped.add(new Skipped(item.id(), item.name(), problems));
                continue;
            }
            Variants v = item.variants();
            items.add(new Exported(item.id(), item.name(), item.version(), item.cities(), item.services(),
                    new Texts(StoreMetadata.fields(target, v.ru()), StoreMetadata.fields(target, v.kk()),
                            StoreMetadata.fields(target, v.en()))));
        }
        return new Export(target.name(), city, vertical, enabled, items, skipped, false);
    }

    private static boolean fits(List<String> named, String wanted) {
        return wanted == null || named.isEmpty() || named.contains(wanted);
    }

    private List<Problem> problems(Target target, ContentItem item) {
        Variants v = item.variants();
        return Stream.of(StoreMetadata.problems(target, "ru", v.ru(), claims), StoreMetadata.problems(target, "kk", v.kk(), claims),
                StoreMetadata.problems(target, "en", v.en(), claims)).flatMap(List::stream).toList();
    }

    private static Target target(String name) {
        return Target.of(name).orElseThrow(() -> invalid("target must be app_store, google_play or landing_page"));
    }

    private static ApiException invalid(String message) {
        return new ApiException(org.springframework.http.HttpStatus.BAD_REQUEST, "validation_failed", message);
    }
}
