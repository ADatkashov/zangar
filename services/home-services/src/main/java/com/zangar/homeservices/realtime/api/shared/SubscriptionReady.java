package com.zangar.homeservices.realtime.api.shared;

import com.zangar.homeservices.realtime.application.RealtimeDispatcher;
import com.zangar.homeservices.realtime.application.RealtimeSessions;
import java.util.Map;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.MessageHandler;
import org.springframework.messaging.simp.SimpMessageHeaderAccessor;
import org.springframework.messaging.simp.SimpMessageType;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.messaging.simp.broker.SimpleBrokerMessageHandler;
import org.springframework.messaging.support.ExecutorChannelInterceptor;

/** Once the broker holds the subscription the session is live: tell the client to replay what it missed. */
class SubscriptionReady implements ExecutorChannelInterceptor {
    private final java.util.function.Supplier<RealtimeSessions> sessions;
    private final java.util.function.Supplier<RealtimeDispatcher> dispatcher;
    private final java.util.function.Supplier<SimpMessagingTemplate> template;

    SubscriptionReady(java.util.function.Supplier<RealtimeSessions> sessions,
                      java.util.function.Supplier<RealtimeDispatcher> dispatcher,
                      java.util.function.Supplier<SimpMessagingTemplate> template) {
        this.sessions = sessions;
        this.dispatcher = dispatcher;
        this.template = template;
    }

    @Override
    public void afterMessageHandled(Message<?> message, MessageChannel channel, MessageHandler handler, Exception ex) {
        if (ex != null || !(handler instanceof SimpleBrokerMessageHandler)
                || SimpMessageHeaderAccessor.getMessageType(message.getHeaders()) != SimpMessageType.SUBSCRIBE) return;
        String sessionId = SimpMessageHeaderAccessor.getSessionId(message.getHeaders());
        dispatcher.get().begin();
        sessions.get().subscribed(sessionId);
        var user = SimpMessageHeaderAccessor.getUser(message.getHeaders());
        if (user == null) return;
        StompAccessInterceptor.send(template.get(), sessionId, user.getName(), Map.of("topic", "session", "action", "ready"));
    }
}
