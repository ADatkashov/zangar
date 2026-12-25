package com.zangar.homeservices.orders.application.control;

import com.zangar.homeservices.orders.application.ControlOrderDtos.*;
import com.zangar.homeservices.orders.infrastructure.ControlOrderListRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlQuery;
import java.time.OffsetDateTime;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Paged, filterable order list for Control. Read-only; the existing unpaged endpoint stays for its current consumers. */
@Service
public class ControlOrderListService {
    private static final Set<String> STATUSES = Set.of("pending", "confirmed", "declined", "cancelled", "assigned", "accepted",
            "en_route", "arrived", "in_progress", "completed");

    private final ControlOrderListRepository repo;
    private final ControlEventLog audit;

    ControlOrderListService(ControlOrderListRepository repo, ControlEventLog audit) {
        this.repo = repo;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    public OrderPage list(String status, String city, UUID offerId, UUID specialistId, OffsetDateTime from, OffsetDateTime to, Boolean problem,
                   String q, int page, int size, String group) {
        if (page < 1 || page > 5000 || size < 1 || size > 100 || (status != null && !status.isEmpty() && !STATUSES.contains(status))
                || (from != null && to != null && !to.isAfter(from)) || (group != null && !group.isEmpty() && !ControlOrderListRepository.isGroup(group))) {
            throw ControlQuery.invalid("Invalid order list parameters");
        }
        String st = ControlQuery.blankToNull(status);
        String text = ControlQuery.text(q);
        String c = ControlQuery.blankToNull(city);
        var items = repo.items(group, st, c, offerId, specialistId, from, to, problem, text, page, size);
        long[] counts = repo.counts(group, st, c, offerId, specialistId, from, to, problem, text);
        return new OrderPage(page, size, counts[0], counts[1], repo.summary(c, offerId, specialistId, from, to, text), items);
    }

    @Transactional
    public OrderDetails details(Jwt actor, UUID id) {
        OrderDetails found = repo.details(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "order_not_found", "Order not found"));
        audit.record(actor, "order_details_read", id);
        return found;
    }
}
