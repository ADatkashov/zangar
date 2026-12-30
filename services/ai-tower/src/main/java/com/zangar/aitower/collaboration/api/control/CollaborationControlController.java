package com.zangar.aitower.collaboration.api.control;

import com.zangar.aitower.collaboration.application.CollaborationService;
import com.zangar.aitower.collaboration.domain.Decision;
import com.zangar.aitower.collaboration.domain.Message;
import com.zangar.aitower.security.Caller;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import java.util.List;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/control")
public class CollaborationControlController {
    record Answer(@NotBlank String answer, String rationale) {}

    private final CollaborationService collaboration;

    CollaborationControlController(CollaborationService collaboration) {
        this.collaboration = collaboration;
    }

    @GetMapping("/messages")
    List<Message> messages() {
        return collaboration.messages();
    }

    @PostMapping("/messages")
    Message send(@AuthenticationPrincipal Caller caller, @RequestBody CollaborationService.NewMessage request) {
        return collaboration.send(caller, Caller.OWNER, request);
    }

    @GetMapping("/decisions")
    List<Decision> decisions() {
        return collaboration.decisions();
    }

    @PostMapping("/decisions/{id}/answer")
    void answer(@AuthenticationPrincipal Caller caller, @PathVariable UUID id, @Valid @RequestBody Answer request) {
        collaboration.answer(caller, Caller.OWNER, id, request.answer(), request.rationale());
    }
}
