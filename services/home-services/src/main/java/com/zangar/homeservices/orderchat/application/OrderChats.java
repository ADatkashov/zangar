package com.zangar.homeservices.orderchat.application;

import com.zangar.homeservices.orderchat.application.ChatViews.Chat;
import com.zangar.homeservices.orderchat.application.ChatViews.Message;
import com.zangar.homeservices.orderchat.application.ChatViews.NewMessage;
import com.zangar.homeservices.orderchat.application.ChatViews.Posted;
import com.zangar.homeservices.orderchat.application.ChatViews.Receipts;
import com.zangar.homeservices.orderchat.domain.ChatRules;
import com.zangar.homeservices.orderchat.infrastructure.OrderChatRepository;
import com.zangar.homeservices.web.ApiException;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Objects;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * The thread of one order. The caller has already authorised its access to the order and runs the transaction.
 * Message text is never logged.
 */
@Component
public class OrderChats {
    public static final String CONSUMER = "consumer";
    public static final String SPECIALIST = "specialist";
    private static final Logger log = LoggerFactory.getLogger(OrderChats.class);

    /** Which page of the history: the latest, the one before a message, or what followed it. */
    public record PageRequest(Long before, Long after, Integer limit) {
        int size() { return limit == null ? ChatRules.PAGE : Math.clamp(limit, 1, ChatRules.MAX_PAGE); }
    }

    private final OrderChatRepository repo;
    private final Clock clock;
    private final MeterRegistry meters;

    OrderChats(OrderChatRepository repo, Clock clock, MeterRegistry meters) {
        this.repo = repo;
        this.clock = clock;
        this.meters = meters;
    }

    /** The client's view: the whole history of the order. */
    public Chat clientChat(UUID bookingId, String subject, PageRequest page) {
        var order = repo.order(bookingId).orElseThrow(OrderChats::notFound);
        long markersFrom = order.specialistId() == null ? 0 : repo.threadStart(bookingId, order.specialistId());
        return participantView(bookingId, null, subject, SPECIALIST, order, page, markersFrom);
    }

    /**
     * The specialist's view: only the thread held with them. The id is the one the caller authorised, never re-read from
     * the order, so a reassignment in between cannot widen what is returned.
     */
    public Chat specialistChat(UUID bookingId, UUID specialistId, String subject, PageRequest page) {
        Objects.requireNonNull(specialistId);
        var order = repo.order(bookingId).filter(o -> specialistId.equals(o.specialistId())).orElseThrow(OrderChats::notFound);
        return participantView(bookingId, specialistId, subject, CONSUMER, order, page, 0);
    }

    private Chat participantView(UUID bookingId, UUID thread, String subject, String other, OrderChatRepository.Order order,
                                 PageRequest page, long markersFrom) {
        var mine = repo.marker(bookingId, subject);
        String closed = ChatRules.closedReason(order.status(), order.specialistId() != null);
        return view(bookingId, thread, page, closed == null, closed, repo.unread(bookingId, thread, other, mine.read()),
                repo.markerOfRole(bookingId, other), mine.read(), markersFrom);
    }

    /** For Control: the whole thread, nothing to write and no markers moved. */
    public Chat observerChat(UUID bookingId, PageRequest page) {
        var order = repo.order(bookingId).orElseThrow(OrderChats::notFound);
        return view(bookingId, null, page, false, ChatRules.closedReason(order.status(), order.specialistId() != null), 0,
                new OrderChatRepository.Marker(0, 0), 0, 0);
    }

    private Chat view(UUID bookingId, UUID thread, PageRequest page, boolean canPost, String closed, int unread,
                      OrderChatRepository.Marker theirs, long myRead, long markersFrom) {
        int size = page.size();
        List<Message> rows = repo.page(bookingId, thread, page.before(), page.after(), size);
        boolean more = rows.size() > size;
        if (more) rows = page.after() != null ? rows.subList(0, size) : rows.subList(1, rows.size());
        return new Chat(rows, more, canPost, closed, unread, theirs.delivered(), theirs.read(), markersFrom, myRead);
    }

    public Posted post(UUID bookingId, String subject, String role, NewMessage request) {
        var order = repo.lockedOrder(bookingId).orElseThrow(OrderChats::notFound);
        var sent = repo.ownMessage(bookingId, subject, request.clientMessageId());
        if (sent.isPresent()) return new Posted(sent.get(), false);
        if (ChatRules.closedReason(order.status(), order.specialistId() != null) != null) {
            throw refuse(HttpStatus.CONFLICT, "chat_closed", "The chat of this order is closed");
        }
        String body = request.body().strip();
        if (body.isEmpty() || body.indexOf('\0') >= 0) {
            throw refuse(HttpStatus.BAD_REQUEST, "validation_failed", "The message is empty");
        }
        var since = OffsetDateTime.now(clock).minus(ChatRules.WINDOW);
        if (repo.countSince(bookingId, subject, since) >= ChatRules.MAX_PER_WINDOW) {
            throw refuse(HttpStatus.TOO_MANY_REQUESTS, "chat_rate_limited", "Too many messages, wait a moment");
        }
        if (repo.count(bookingId) >= ChatRules.MAX_MESSAGES) {
            throw refuse(HttpStatus.CONFLICT, "chat_full", "The chat of this order is full");
        }
        repo.insert(UUID.randomUUID(), request.clientMessageId(), bookingId, order.specialistId(), role, subject, body);
        var message = repo.ownMessage(bookingId, subject, request.clientMessageId()).orElseThrow();
        meters.counter("zangar.orderchat.messages", "role", role).increment();
        log.info("order chat message stored booking={} seq={} role={}", bookingId, message.seq(), role);
        return new Posted(message, true);
    }

    /** @param thread the specialist's own thread, to which their markers are limited; null for the client */
    public void receipts(UUID bookingId, UUID thread, String subject, String role, Receipts receipts) {
        long read = receipts.read() == null ? 0 : receipts.read();
        long delivered = Math.max(read, receipts.delivered() == null ? 0 : receipts.delivered());
        if (delivered > 0) repo.receipt(bookingId, thread, subject, role, delivered, read);
    }

    private ApiException refuse(HttpStatus status, String code, String message) {
        meters.counter("zangar.orderchat.rejected", "reason", code).increment();
        return new ApiException(status, code, message);
    }

    public static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "order_not_found", "Order not found");
    }
}
