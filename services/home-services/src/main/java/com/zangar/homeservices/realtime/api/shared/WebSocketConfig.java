package com.zangar.homeservices.realtime.api.shared;

import com.zangar.homeservices.realtime.application.RealtimeDispatcher;
import com.zangar.homeservices.realtime.application.RealtimeProperties;
import com.zangar.homeservices.realtime.application.RealtimeSessions;
import com.zangar.homeservices.realtime.application.SignalSink;
import com.zangar.homeservices.security.SecurityConfig;
import com.zangar.homeservices.onboarding.application.BusinessEntitlements;
import java.io.IOException;
import com.zangar.homeservices.shared.Shards;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.messaging.Message;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.messaging.simp.config.ChannelRegistration;
import org.springframework.messaging.simp.config.MessageBrokerRegistry;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.MessageBuilder;
import org.springframework.scheduling.concurrent.ThreadPoolTaskScheduler;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.config.annotation.EnableWebSocketMessageBroker;
import org.springframework.web.socket.config.annotation.StompEndpointRegistry;
import org.springframework.web.socket.config.annotation.WebSocketMessageBrokerConfigurer;
import org.springframework.web.socket.config.annotation.WebSocketTransportRegistration;
import org.springframework.web.socket.handler.WebSocketHandlerDecorator;
import org.springframework.web.socket.messaging.StompSubProtocolErrorHandler;

/** STOMP over WebSocket at {@code /ws}. TLS ends at the platform edge, so clients connect with wss. */
@Configuration
@ConditionalOnWebApplication
@EnableWebSocketMessageBroker
class WebSocketConfig implements WebSocketMessageBrokerConfigurer {
    private static final long HEARTBEAT_MILLIS = 10_000;
    private static final int MAX_FRAME_BYTES = 16 * 1024;

    private final RealtimeProperties properties;
    private final ObjectProvider<JwtDecoder> decoder;
    private final ObjectProvider<BusinessEntitlements> entitlements;
    private final ObjectProvider<RealtimeSessions> sessions;
    private final ObjectProvider<RealtimeDispatcher> dispatcher;
    private final ObjectProvider<SimpMessagingTemplate> template;
    private final ObjectProvider<Shards> shards;

    WebSocketConfig(RealtimeProperties properties, ObjectProvider<JwtDecoder> decoder,
                    ObjectProvider<BusinessEntitlements> entitlements, ObjectProvider<RealtimeSessions> sessions,
                    ObjectProvider<RealtimeDispatcher> dispatcher, ObjectProvider<SimpMessagingTemplate> template,
                    ObjectProvider<Shards> shards) {
        this.shards = shards;
        this.properties = properties;
        this.decoder = decoder;
        this.entitlements = entitlements;
        this.sessions = sessions;
        this.dispatcher = dispatcher;
        this.template = template;
    }

    @Bean
    SignalSink signalSink(ObjectProvider<SimpMessagingTemplate> messaging) {
        return (sessionId, user, signal) -> StompAccessInterceptor.send(messaging.getObject(), sessionId, user, signal);
    }

    @Bean
    ThreadPoolTaskScheduler realtimeHeartbeats() {
        var scheduler = new ThreadPoolTaskScheduler();
        scheduler.setPoolSize(1);
        scheduler.setThreadNamePrefix("realtime-heartbeat-");
        return scheduler;
    }

    @Override
    public void configureMessageBroker(MessageBrokerRegistry registry) {
        registry.enableSimpleBroker("/queue").setTaskScheduler(realtimeHeartbeats())
                .setHeartbeatValue(new long[]{HEARTBEAT_MILLIS, HEARTBEAT_MILLIS});
        registry.setApplicationDestinationPrefixes("/app");
        registry.setUserDestinationPrefix("/user");
        // The own queue reaches the broker through this channel, after user-destination resolution.
        registry.configureBrokerChannel().interceptors(
                new SubscriptionReady(sessions::getObject, dispatcher::getObject, template::getObject));
    }

    @Override
    public void registerStompEndpoints(StompEndpointRegistry registry) {
        // Native apps send no Origin. Browsers are refused unless same-origin or listed in configuration.
        var endpoint = registry.addEndpoint("/ws");
        var origins = properties.allowedOrigins().stream().filter(o -> !o.isBlank()).toArray(String[]::new);
        if (origins.length > 0) endpoint.setAllowedOrigins(origins);
        registry.setErrorHandler(new StompSubProtocolErrorHandler() {
            @Override
            public Message<byte[]> handleClientMessageProcessingError(Message<byte[]> client, Throwable ex) {
                StompHeaderAccessor error = StompHeaderAccessor.create(StompCommand.ERROR);
                // Only the stable code: no stack trace, class name or token detail goes to the client.
                Throwable cause = ex instanceof org.springframework.messaging.MessageDeliveryException ? ex : ex.getCause();
                String code = cause instanceof org.springframework.messaging.MessageDeliveryException d && d.getCause() == null
                        ? d.getMessage() : "error";
                error.setMessage(code);
                error.setLeaveMutable(true);
                return MessageBuilder.createMessage(new byte[0], error.getMessageHeaders());
            }
        });
    }

    @Override
    public void configureClientInboundChannel(ChannelRegistration registration) {
        var converter = SecurityConfig.converter(entitlements.getObject());
        registration.interceptors(new StompAccessInterceptor(jwt -> decoder.getObject().decode(jwt), converter,
                sessions.getObject(), shards.getObject()));
    }

    @Override
    public void configureWebSocketTransport(WebSocketTransportRegistration registry) {
        registry.setMessageSizeLimit(MAX_FRAME_BYTES);
        registry.setSendBufferSizeLimit(256 * 1024);
        registry.setSendTimeLimit(10_000);
        registry.addDecoratorFactory(this::track);
    }

    private WebSocketHandler track(WebSocketHandler delegate) {
        return new WebSocketHandlerDecorator(delegate) {
            @Override
            public void afterConnectionEstablished(WebSocketSession session) throws Exception {
                if (!sessions.getObject().open(session.getId(), () -> close(session))) {
                    session.close(CloseStatus.SERVICE_OVERLOAD);
                    return;
                }
                super.afterConnectionEstablished(session);
            }

            @Override
            public void afterConnectionClosed(WebSocketSession session, CloseStatus status) throws Exception {
                sessions.getObject().remove(session.getId());
                super.afterConnectionClosed(session, status);
            }
        };
    }

    private static void close(WebSocketSession session) {
        try {
            session.close(CloseStatus.POLICY_VIOLATION);
        } catch (IOException ignored) {
            // Already gone.
        }
    }
}
