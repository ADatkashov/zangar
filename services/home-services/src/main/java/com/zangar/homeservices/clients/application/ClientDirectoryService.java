package com.zangar.homeservices.clients.application;

import com.zangar.homeservices.clients.application.ClientDtos.*;
import com.zangar.homeservices.clients.infrastructure.ClientDirectoryRepository;
import com.zangar.homeservices.operators.application.ControlAuditLog;
import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.operators.domain.OperatorRole;
import com.zangar.homeservices.web.ApiException;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Read side of the client directory (slots 010-013). Every personal view is audited (ADR-017). */
@Service
public class ClientDirectoryService {
    private final ClientDirectoryRepository clients;
    private final OperatorDirectory operators;
    private final ControlAuditLog audit;

    public ClientDirectoryService(ClientDirectoryRepository clients, OperatorDirectory operators, ControlAuditLog audit) {
        this.clients = clients;
        this.operators = operators;
        this.audit = audit;
    }

    @Transactional
    public ClientOverview overview(Jwt actor, String subject) {
        String name = clients.displayName(subject).orElse(null);
        Block block = clients.block(subject).orElse(null);
        Map<String, Long> byStatus = clients.ordersByStatus(subject);
        long total = byStatus.values().stream().mapToLong(Long::longValue).sum();
        if (total == 0 && name == null && block == null) {
            throw new ApiException(HttpStatus.NOT_FOUND, "client_not_found", "No such client");
        }
        var span = clients.orderSpan(subject);
        var reviews = clients.reviewStats(subject);
        var disputes = clients.disputeStats(subject);
        record(actor, "client.viewed", subject);
        return new ClientOverview(subject, name, new OrderStats(total, byStatus, span[0], span[1]), reviews, disputes, block);
    }

    @Transactional
    public ClientOrderPage orders(Jwt actor, String subject, int limit, int offset) {
        requireKnown(subject);
        long total = clients.countOrders(subject);
        var items = clients.orders(subject, limit, offset);
        record(actor, "client.orders_viewed", subject);
        return new ClientOrderPage(total, items);
    }

    @Transactional
    public ClientAddressPage addresses(Jwt actor, String subject, int limit, int offset) {
        requireKnown(subject);
        long total = clients.countAddresses(subject);
        var items = clients.addresses(subject, limit, offset);
        record(actor, "client.addresses_viewed", subject);
        return new ClientAddressPage(total, items);
    }

    @Transactional
    public ClientFeedbackPage feedback(Jwt actor, String subject, String kind, int limit, int offset) {
        requireKnown(subject);
        ClientFeedbackPage page;
        if ("disputes".equals(kind)) {
            long total = clients.countDisputes(subject);
            var items = clients.disputes(subject, limit, offset);
            page = new ClientFeedbackPage(kind, total, java.util.List.of(), items);
        } else {
            long total = clients.countReviews(subject);
            var items = clients.reviews(subject, limit, offset);
            page = new ClientFeedbackPage("reviews", total, items, java.util.List.of());
        }
        record(actor, "client.feedback_viewed", subject);
        return page;
    }

    static final int EXPORT_MAX = 20_000;

    public record Export(java.util.List<String> header, java.util.List<java.util.List<Object>> rows, boolean truncated) {}

    /**
     * Customers who placed orders (ref 130) as CSV: the same population as the list, with the block flag. Only what the service
     * owns: no phone, e-mail or registration date. The export is audited.
     */
    @Transactional
    public Export export(Jwt actor) {
        java.util.List<java.util.List<Object>> rows = clients.exportRows(EXPORT_MAX + 1);
        record(actor, "client.exported", "all");
        boolean truncated = rows.size() > EXPORT_MAX;
        return new Export(java.util.List.of("client_id", "name", "orders", "first_order_at", "last_order_at", "blocked"),
                truncated ? rows.subList(0, EXPORT_MAX) : rows, truncated);
    }

    public BlockedPage blocked(int limit, int offset) {
        long total = clients.countBlocked();
        var items = clients.blocked(limit, offset);
        return new BlockedPage(total, items);
    }

    private void requireKnown(String subject) {
        boolean known = clients.known(subject);
        if (!known) throw new ApiException(HttpStatus.NOT_FOUND, "client_not_found", "No such client");
    }

    private void record(Jwt actor, String action, String subject) {
        OperatorRole role = operators.roleOf(actor.getSubject())
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
        audit.record(actor, role, action, "client", subject, null, null, null);
    }
}
