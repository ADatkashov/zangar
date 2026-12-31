package com.zangar.aitower.collaboration.application;

import com.zangar.aitower.collaboration.domain.Decision;
import com.zangar.aitower.collaboration.domain.Message;
import com.zangar.aitower.collaboration.infrastructure.CollaborationRepository;
import com.zangar.aitower.registry.application.RegistryService;
import com.zangar.aitower.security.Caller;
import com.zangar.aitower.shared.Audit;
import com.zangar.aitower.web.ApiException;
import java.time.Clock;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class CollaborationService {
    static final int MAX_THREAD_DEPTH = 8;

    public record NewMessage(String recipient, String type, Integer priority, String subject, String body, UUID taskId,
                             UUID replyTo, String idempotencyKey) {}

    public record NewDecision(Decision.Category category, String question, String context, List<String> options,
                              String recommendation, UUID taskId) {}

    private final CollaborationRepository repository;
    private final RegistryService registry;
    private final Audit audit;
    private final Clock clock;

    CollaborationService(CollaborationRepository repository, RegistryService registry, Audit audit, Clock clock) {
        this.repository = repository;
        this.registry = registry;
        this.audit = audit;
        this.clock = clock;
    }

    /** Re-sending with the same key returns the first message. Reply chains are bounded to stop agent loops. */
    @Transactional
    public Message send(Caller caller, String sender, NewMessage request) {
        requireActor(caller, sender);
        if (request.idempotencyKey() == null || request.idempotencyKey().isBlank()) {
            throw ApiException.badRequest("idempotency_key_required", "A message carries an idempotency key");
        }
        if (!Caller.OWNER.equals(request.recipient())) {
            registry.require(request.recipient());
        }
        int depth = 0;
        if (request.replyTo() != null) {
            depth = repository.message(request.replyTo()).orElseThrow(() -> ApiException.notFound("Message")).threadDepth() + 1;
        }
        if (depth > MAX_THREAD_DEPTH) {
            throw ApiException.conflict("thread_too_long", "Raise a decision instead of replying again");
        }
        var message = new Message(UUID.randomUUID(), sender, request.recipient(), request.type(),
                request.priority() == null ? 2 : request.priority(), request.subject(), request.body(), request.taskId(),
                request.replyTo(), depth, "PENDING", clock.instant(), null, null);
        if (!repository.add(message, request.idempotencyKey())) {
            return repository.byKey(sender, request.idempotencyKey()).orElseThrow();
        }
        audit.record(sender, "message.send", message.id(), "to=" + message.recipient() + " type=" + message.type());
        return message;
    }

    @Transactional
    public List<Message> deliver(Caller caller, String recipient) {
        requireActor(caller, recipient);
        return repository.deliver(recipient, clock.instant());
    }

    @Transactional
    public void acknowledge(Caller caller, String recipient, UUID id) {
        requireActor(caller, recipient);
        if (repository.acknowledge(id, recipient, clock.instant()) == 0) {
            throw ApiException.notFound("Delivered message");
        }
    }

    public List<Message> messages() {
        return repository.latest();
    }

    /** An already known question returns the existing record, answered or not. */
    @Transactional
    public Decision ask(Caller caller, String initiator, NewDecision request) {
        requireActor(caller, initiator);
        var decision = new Decision(UUID.randomUUID(), request.category(), request.question(), request.context(),
                request.options(), request.recommendation(), initiator, request.category().responsible(), request.taskId(),
                null, null, null, clock.instant(), null);
        repository.add(decision);
        var stored = repository.byQuestion(Decision.questionKey(request.category(), request.question())).orElseThrow();
        if (stored.id().equals(decision.id())) {
            audit.record(initiator, "decision.ask", decision.id(), "responsible=" + decision.responsible());
        }
        return stored;
    }

    @Transactional
    public void answer(Caller caller, String by, UUID id, String answer, String rationale) {
        requireActor(caller, by);
        var decision = repository.decision(id).orElseThrow(() -> ApiException.notFound("Decision"));
        if (!caller.owner() && !decision.responsible().equals(by)) {
            throw ApiException.forbidden("not_responsible", "Only " + decision.responsible() + " or the owner may decide");
        }
        if (!caller.owner() && caller.mayActAs(decision.initiator())) {
            throw ApiException.forbidden("not_independent", "The runtime that asked cannot answer");
        }
        if (repository.answer(id, answer, rationale, by, clock.instant()) == 0) {
            throw ApiException.conflict("already_decided", "A decision is not overwritten");
        }
        audit.record(by, "decision.answer", id, "category=" + decision.category());
    }

    public List<Decision> decisions() {
        return repository.decisions();
    }

    public long openDecisions() {
        return repository.openDecisions();
    }

    private static void requireActor(Caller caller, String actor) {
        boolean allowed = caller.owner() ? Caller.OWNER.equals(actor) : caller.mayActAs(actor);
        if (!allowed) {
            throw ApiException.forbidden("agent_not_in_scope", "This token may not act as " + actor);
        }
    }
}
