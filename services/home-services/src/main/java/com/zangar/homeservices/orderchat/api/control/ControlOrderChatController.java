package com.zangar.homeservices.orderchat.api.control;

import com.zangar.homeservices.orderchat.application.ChatViews;
import com.zangar.homeservices.orderchat.application.OrderChats;
import com.zangar.homeservices.orderchat.application.control.ControlOrderChatService;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
class ControlOrderChatController {
    private final ControlOrderChatService chats;

    ControlOrderChatController(ControlOrderChatService chats) { this.chats = chats; }

    @GetMapping("/api/v1/control/orders/{id}/chat")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'CHAT_REVIEW')")
    ChatViews.Chat chat(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                        @RequestParam(required = false) Long before, @RequestParam(required = false) Integer limit) {
        return chats.chat(jwt, id, new OrderChats.PageRequest(before, null, limit));
    }
}
