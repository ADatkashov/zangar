package com.zangar.homeservices.orderchat.api.client;

import com.zangar.homeservices.orderchat.application.ChatViews;
import com.zangar.homeservices.orderchat.application.OrderChats;
import com.zangar.homeservices.orderchat.application.client.ClientOrderChatService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
class ClientOrderChatController {
    private final ClientOrderChatService chats;

    ClientOrderChatController(ClientOrderChatService chats) { this.chats = chats; }

    @GetMapping("/api/v1/booking-requests/{id}/chat")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ChatViews.Chat chat(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                        @RequestParam(required = false) Long before, @RequestParam(required = false) Long after,
                        @RequestParam(required = false) Integer limit) {
        return chats.chat(jwt.getSubject(), id, new OrderChats.PageRequest(before, after, limit));
    }

    @PostMapping("/api/v1/booking-requests/{id}/chat/messages")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ChatViews.Message> post(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                           @Valid @RequestBody ChatViews.NewMessage message) {
        var posted = chats.post(jwt.getSubject(), id, message);
        return ResponseEntity.status(posted.created() ? HttpStatus.CREATED : HttpStatus.OK).body(posted.message());
    }

    @PutMapping("/api/v1/booking-requests/{id}/chat/receipts")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void receipts(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ChatViews.Receipts receipts) {
        chats.receipts(jwt.getSubject(), id, receipts);
    }
}
