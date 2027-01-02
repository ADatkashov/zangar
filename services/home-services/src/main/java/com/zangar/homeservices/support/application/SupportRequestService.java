package com.zangar.homeservices.support.application;

import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.support.application.SupportModels.SupportInput;
import com.zangar.homeservices.support.application.SupportModels.SupportView;
import com.zangar.homeservices.support.infrastructure.SupportRequestRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Support requests and their threads, shared by customers, specialists and Control. */
@Service
public class SupportRequestService {
    static final int MAX_OPEN_PER_USER = 5;

    public record Result(SupportView view, boolean created) {}
    public record Posted(ThreadMessageView view, boolean created) {}

    private final SupportRequestRepository requests;

    SupportRequestService(SupportRequestRepository requests) {
        this.requests = requests;
    }

    public List<SupportView> mine(String owner) {
        return requests.mine(owner);
    }

    @Transactional
    public Result create(String owner, UUID id, SupportInput in) { return createInternal(owner, id, in, false); }

    /** Creation shared by customers and specialists. Runs in the caller's transaction. */
    public Result createInternal(String owner, UUID id, SupportInput in, boolean proScope) {
        requests.lockOwner(owner);
        var existing = requests.ownerOf(id);
        if (existing.isPresent()) {
            if (!existing.get().equals(owner)) throw notFound();
            return new Result(requests.get(id), false);
        }
        String message = in.message().strip();
        if (message.length() < 5) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_support_request", "Message is too short");
        if (in.bookingId() != null) {
            // Only an own order may be attached; someone else's id is indistinguishable from a missing one.
            boolean own = requests.countOwnBookings(in.bookingId(), owner, proScope) > 0;
            if (!own) throw new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Order not found");
        }
        long open = requests.countOpen(owner);
        if (open >= MAX_OPEN_PER_USER) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "support_limit", "At most " + MAX_OPEN_PER_USER + " open requests");
        List<UUID> photoIds = in.photoIds() == null ? List.of() : in.photoIds().stream().distinct().toList();
        if (in.photoIds() != null && photoIds.size() != in.photoIds().size()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is listed twice");
        }
        requests.insert(id, owner, in.category(), in.bookingId(), message);
        if (!photoIds.isEmpty()) {
            // Attachments at creation (ref 42): the opening message carries the photos atomically with the
            // request, so a bad photo id rolls the whole creation back. The id is deterministic per request.
            UUID openingId = UUID.nameUUIDFromBytes(("support-opening:" + id).getBytes(java.nio.charset.StandardCharsets.UTF_8));
            requests.insertOpeningMessage(openingId, id, proScope ? "pro" : "consumer", owner, message);
            int attached = requests.attachOpeningPhotos(openingId, id, owner, photoIds);
            if (attached != photoIds.size()) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is missing, not uploaded or already used");
            }
        }
        return new Result(requests.get(id), true);
    }

    /** The still unanswered request a repeated send already created, so that it is not raised twice. Runs in the caller's transaction. */
    public Optional<SupportView> unanswered(String owner, UUID bookingId, String message) {
        requests.lockOwner(owner);
        return requests.openSame(owner, bookingId, message.strip()).map(requests::get);
    }

    public SupportView own(String owner, UUID id) {
        return requests.own(owner, id).orElseThrow(SupportRequestService::notFound);
    }

    public static ApiException notFound() { return new ApiException(HttpStatus.NOT_FOUND, "support_request_not_found", "Request not found"); }

    // ---- support threads ----------------------------------------------------------------------------------------------

    public List<ThreadMessageView> messages(String owner, UUID id) {
        own(owner, id);
        return requests.thread(id);
    }

    public List<ThreadMessageView> controlMessages(UUID id) {
        requireExists(id);
        return requests.thread(id);
    }

    public void requireExists(UUID id) {
        if (requests.count(id) == 0) throw notFound();
    }

    /**
     * Posts one thread message (client-generated id: a retry replays). A consumer reply reopens the request and
     * clears the mirrored last reply; a Control reply answers it again. The thread itself is the source of truth.
     */
    @Transactional
    public Posted postMessage(String author, String role, UUID supportId, ThreadMessageInput in) {
        if ("control".equals(role)) requireExists(supportId); else own(author, supportId);
        String body = in.body().strip();
        List<UUID> photoIds = in.photoIds() == null ? List.of() : in.photoIds().stream().distinct().toList();
        if (in.photoIds() != null && photoIds.size() != in.photoIds().size()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is listed twice");
        }
        int inserted = requests.insertMessage(in.id(), supportId, role, author, body);
        if (inserted == 0) {
            var existing = requests.threadOfMessage(in.id());
            if (existing.isEmpty() || !existing.get().equals(supportId)) {
                throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "This message id belongs to another thread");
            }
            return new Posted(requests.message(in.id()).orElseThrow(), false);
        }
        if (!photoIds.isEmpty()) {
            if (requests.attachPhotos(in.id(), supportId, author, "control".equals(role), photoIds) != photoIds.size()) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is missing, not uploaded or already used");
            }
        }
        if ("control".equals(role)) {
            requests.markAnswered(supportId, body);
        } else {
            requests.reopen(supportId);
        }
        return new Posted(requests.message(in.id()).orElseThrow(), true);
    }
}
