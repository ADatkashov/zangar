package com.zangar.homeservices.orders.application.control;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.orders.application.ControlOrderDtos.Feed;
import com.zangar.homeservices.orders.application.ControlOrderDtos.Item;
import com.zangar.homeservices.orders.infrastructure.ControlOrderCommunicationsRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * What Control can see about communication on one order (slot 044), only from data that is really stored: the order
 * history, dispute and support threads, call requests (never recordings or numbers), operator actions and internal notes.
 * There are no in-order chat messages between client and specialist, so none are shown.
 */
@Service
public class ControlOrderCommunications {
    static final int LIMIT = 200;

    private final ControlOrderCommunicationsRepository repo;
    private final ControlEventLog audit;

    ControlOrderCommunications(ControlOrderCommunicationsRepository repo, ControlEventLog audit) {
        this.repo = repo;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    public Feed feed(UUID id) {
        if (!repo.orderExists(id)) throw BookingAccess.notFound();
        List<Item> rows = repo.feed(id, LIMIT + 1);
        boolean truncated = rows.size() > LIMIT;
        return new Feed(id, truncated ? rows.subList(0, LIMIT) : rows, truncated);
    }

    @Transactional
    public Item addNote(Jwt actor, UUID id, String body) {
        String text = body == null ? "" : body.strip();
        if (text.isEmpty() || text.length() > 1000) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_note", "A note must be 1 to 1000 characters");
        if (!repo.orderExists(id)) throw BookingAccess.notFound();
        OffsetDateTime at = repo.addNote(id, actor.getSubject(), text);
        Item item = new Item("internal_note", WireTime.iso(at), "control", "note", text);
        audit.record(actor, "order.note", id);
        return item;
    }
}
