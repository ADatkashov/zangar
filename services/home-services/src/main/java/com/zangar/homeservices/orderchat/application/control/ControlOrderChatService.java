package com.zangar.homeservices.orderchat.application.control;

import com.zangar.homeservices.operators.application.ControlAuditLog;
import com.zangar.homeservices.operators.application.OperatorGuard;
import com.zangar.homeservices.orderchat.application.ChatViews.Chat;
import com.zangar.homeservices.orderchat.application.OrderChats;
import com.zangar.homeservices.orderchat.infrastructure.OrderChatRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Reading somebody's private chat needs a case about that order, and leaves a trace. */
@Service
public class ControlOrderChatService {
    private final OrderChatRepository orders;
    private final OrderChats chats;
    private final OperatorGuard operators;
    private final ControlAuditLog audit;

    ControlOrderChatService(OrderChatRepository orders, OrderChats chats, OperatorGuard operators, ControlAuditLog audit) {
        this.orders = orders;
        this.chats = chats;
        this.operators = operators;
        this.audit = audit;
    }

    @Transactional
    public Chat chat(Jwt actor, UUID bookingId, OrderChats.PageRequest page) {
        orders.order(bookingId).orElseThrow(OrderChats::notFound);
        if (!orders.hasCase(bookingId)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "no_case", "No dispute or support request about this order");
        }
        audit.record(actor, operators.roleOrDeny(actor), "order.chat_read", "order", bookingId.toString(), null, null, null);
        return chats.observerChat(bookingId, page);
    }
}
