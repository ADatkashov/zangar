package com.zangar.aitower.collaboration.api.runner;

import com.zangar.aitower.collaboration.application.CollaborationService;
import com.zangar.aitower.collaboration.domain.Decision;
import com.zangar.aitower.collaboration.domain.Message;
import com.zangar.aitower.security.Caller;
import java.util.List;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Agent-side messaging. The agent in the path must be in the runner token's scope. */
@RestController
@RequestMapping("/api/v1/runner/agents/{agentId}")
public class CollaborationRunnerController {
    record Answer(String answer, String rationale) {}

    private final CollaborationService collaboration;

    CollaborationRunnerController(CollaborationService collaboration) {
        this.collaboration = collaboration;
    }

    @PostMapping("/messages")
    Message send(@AuthenticationPrincipal Caller caller, @PathVariable String agentId,
                 @RequestBody CollaborationService.NewMessage request) {
        return collaboration.send(caller, agentId, request);
    }

    @GetMapping("/inbox")
    List<Message> inbox(@AuthenticationPrincipal Caller caller, @PathVariable String agentId) {
        return collaboration.deliver(caller, agentId);
    }

    @PostMapping("/inbox/{id}/ack")
    void acknowledge(@AuthenticationPrincipal Caller caller, @PathVariable String agentId, @PathVariable UUID id) {
        collaboration.acknowledge(caller, agentId, id);
    }

    @PostMapping("/decisions")
    Decision ask(@AuthenticationPrincipal Caller caller, @PathVariable String agentId,
                 @RequestBody CollaborationService.NewDecision request) {
        return collaboration.ask(caller, agentId, request);
    }

    @PostMapping("/decisions/{id}/answer")
    void answer(@AuthenticationPrincipal Caller caller, @PathVariable String agentId, @PathVariable UUID id,
                @RequestBody Answer request) {
        collaboration.answer(caller, agentId, id, request.answer(), request.rationale());
    }
}
