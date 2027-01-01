package com.zangar.homeservices.disputes.application.control;

import com.zangar.homeservices.booking.application.control.OperatorOrderSettlement;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.disputes.application.DisputeViews.ResolveDispute;
import com.zangar.homeservices.disputes.application.ControlDisputeDtos.*;
import com.zangar.homeservices.disputes.infrastructure.ControlDisputeRepository;
import static com.zangar.homeservices.shared.Texts.blankToNull;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ControlQuery;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Paged dispute queue and history, the dispute card with evidence, and the decision with an optional same-transaction refund. */
@Service
public class ControlDisputeService {
    private static final ZoneId ZONE = WireTime.ZONE;
    private static final Set<String> STATUSES = Set.of("open", "resolved", "rejected", "cancelled");
    private static final Set<String> REASONS = Set.of("price", "quality", "no_show", "damage", "other");

    private final ControlDisputeRepository repo;
    private final ControlDisputeThreadService disputes;
    private final ControlDisputeRefunds refunds;
    private final ControlEventLog audit;
    private final OperatorOrderSettlement settlement;

    ControlDisputeService(ControlDisputeRepository repo, ControlDisputeThreadService disputes, ControlDisputeRefunds refunds, ControlEventLog audit,
                          OperatorOrderSettlement settlement) {
        this.settlement = settlement;
        this.repo = repo;
        this.disputes = disputes;
        this.refunds = refunds;
        this.audit = audit;
    }

    private static String blank(String v) {
        return v == null || v.isBlank() ? null : v.strip();
    }

    @Transactional(readOnly = true)
    public Page page(String status, String reason, UUID partnerId, String q, LocalDate from, LocalDate to, String sort, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        check(status, reason, from, to);
        String order = switch (sort == null || sort.isBlank() ? "newest" : sort) {
            case "newest" -> "d.created_at DESC, d.id DESC";
            case "oldest" -> "d.created_at ASC, d.id ASC";
            default -> throw ControlQuery.invalid("sort must be newest or oldest");
        };
        OffsetDateTime f = start(from);
        OffsetDateTime t = end(to);
        String text = ControlQuery.text(q);
        return repo.page(status, reason, partnerId, text, f, t, order, limit, offset);
    }

    static final int EXPORT_MAX = 20_000;

    public record Export(List<String> header, List<List<Object>> rows, boolean truncated) {}

    /** The queue under the same filters as CSV (ref 181). No client name or subject. */
    @Transactional
    public Export export(Jwt actor, String status, String reason, String q, LocalDate from, LocalDate to) {
        check(status, reason, from, to);
        List<List<Object>> rows = repo.export(status, reason, start(from), end(to), ControlQuery.text(q), EXPORT_MAX);
        audit.record(actor, "dispute.export", "disputes");
        boolean truncated = rows.size() > EXPORT_MAX;
        return new Export(List.of("dispute_id", "order_number", "service", "company", "specialist", "reason", "status", "price_from", "currency",
                "created_at", "resolved_at"), truncated ? rows.subList(0, EXPORT_MAX) : rows, truncated);
    }

    private static void check(String status, String reason, LocalDate from, LocalDate to) {
        if (blankToNull(status) != null && !STATUSES.contains(status)) throw ControlQuery.invalid("Unknown status");
        if (blankToNull(reason) != null && !REASONS.contains(reason)) throw ControlQuery.invalid("Unknown reason");
        if (from != null && to != null && to.isBefore(from)) throw ControlQuery.invalid("to must not be before from");
    }

    private static OffsetDateTime start(LocalDate from) {
        return from == null ? null : from.atStartOfDay(ZONE).toOffsetDateTime();
    }

    private static OffsetDateTime end(LocalDate to) {
        return to == null ? null : to.plusDays(1).atStartOfDay(ZONE).toOffsetDateTime();
    }

    @Transactional(readOnly = true)
    public Detail detail(UUID id) {
        return repo.detail(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
    }

    /** A dispute upheld on an unfinished order ends the order; nothing else may move it. */
    private static void checkOrderDecision(String orderStatus, String outcome, Integer refundTenge, String orderAction, Integer amountTenge) {
        boolean open = "in_progress".equals(orderStatus);
        if (open && "resolved".equals(outcome) && orderAction == null) {
            throw unprocessable("order_action_required", "The order is not finished: complete it for an amount or cancel it");
        }
        if (orderAction != null && (!open || !"resolved".equals(outcome) || refundTenge != null)) {
            throw unprocessable("order_action_invalid", "Only an upheld dispute on an order in progress ends the order, without a refund");
        }
        if ("complete".equals(orderAction) != (amountTenge != null)) {
            throw unprocessable("order_action_invalid", "Completing needs the amount; nothing else takes one");
        }
    }

    private static ApiException unprocessable(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, message);
    }

    /**
     * Decides an open dispute and, when {@code refundTenge} is set, returns that amount of the order's payment in the same transaction.
     * {@code key} makes the whole decision idempotent: a retry with the same key after success replays the stored outcome.
     */
    @Transactional
    public Decision decide(Jwt actor, UUID id, UUID key, String outcome, String resolution, Integer refundTenge,
                           String orderAction, Integer amountTenge, boolean anyAmount) {
        repo.lock(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "dispute_not_found", "Dispute not found"));
        String text = resolution == null ? "" : resolution.strip();
        String hash = ControlDisputeRefunds.hash(id, outcome, orderAction == null && amountTenge == null ? text
                : text + "\u0000" + orderAction + "\u0000" + amountTenge, refundTenge);
        var prior = refunds.prior(actor.getSubject(), key, hash);
        if (prior.isPresent()) {
            return new Decision(detail(id), prior.get(), true, refunds.requestedBy(id, key));
        }
        if (refundTenge != null && !"resolved".equals(outcome)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "refund_requires_resolution", "A refund can accompany only a resolved dispute");
        }
        String status = repo.status(id);
        if (!"open".equals(status)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The dispute is already decided");
        }
        checkOrderDecision(disputes.orderStatus(id), outcome, refundTenge, orderAction, amountTenge);
        if (refundTenge != null) {
            refunds.checkRefundable(id, refundTenge);
        }
        disputes.resolveDispute(actor.getSubject(), id, new ResolveDispute(outcome, text));
        if (orderAction != null) {
            UUID order = detail(id).bookingId();
            if ("complete".equals(orderAction)) {
                settlement.complete(actor.getSubject(), order, amountTenge, anyAmount);
                audit.record(actor, "dispute.order_completed", id);
            } else {
                settlement.cancel(actor.getSubject(), order);
                audit.record(actor, "dispute.order_cancelled", id);
            }
        }
        var result = refundTenge == null ? new ControlDisputeRefunds.Result(0, 0) : refunds.refund(id, key, refundTenge, actor.getSubject(), text);
        refunds.record(actor.getSubject(), key, id, hash, outcome, result.refundedTenge());
        audit.record(actor, "dispute." + outcome, id);
        return new Decision(detail(id), result.refundedTenge(), false, result.returnRequestedTenge());
    }
}
