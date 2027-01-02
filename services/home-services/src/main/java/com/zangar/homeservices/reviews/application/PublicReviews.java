package com.zangar.homeservices.reviews.application;

import com.zangar.homeservices.reviews.application.PublicReviewViews.PublicReview;
import com.zangar.homeservices.reviews.application.PublicReviewViews.PublicReviewPage;
import com.zangar.homeservices.reviews.infrastructure.PublicReviewRepository;
import com.zangar.homeservices.reviews.infrastructure.PublicReviewRepository.Subject;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

/** The review lists of a catalog service and of a master: only what Control has published, on completed orders. */
@Service
public class PublicReviews {
    private static final int MAX_SIZE = 50;
    private static final int MAX_PAGE = 1000;

    private final PublicReviewRepository repo;

    PublicReviews(PublicReviewRepository repo) {
        this.repo = repo;
    }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public PublicReviewPage ofService(UUID service, int page, int size) {
        return page(Subject.SERVICE, service, page, size, "service_not_found", "Service not found");
    }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public PublicReviewPage ofMaster(UUID master, int page, int size) {
        return page(Subject.MASTER, master, page, size, "master_not_found", "Master not found");
    }

    private PublicReviewPage page(Subject subject, UUID id, int page, int size, String missingCode, String missing) {
        if (page < 0 || page > MAX_PAGE || size < 1 || size > MAX_SIZE) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid page");
        }
        if (!repo.visible(subject, id)) throw new ApiException(HttpStatus.NOT_FOUND, missingCode, missing);
        long total = repo.total(subject, id);
        List<PublicReview> items = repo.page(subject, id, size, (long) page * size);
        return new PublicReviewPage(total, items, (long) page * size + items.size() < total);
    }
}
