package com.zangar.homeservices.realtime.api.shared;

import com.zangar.homeservices.realtime.application.RealtimeSessions;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.shared.Shards;
import org.springframework.core.convert.converter.Converter;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.MessageDeliveryException;
import org.springframework.messaging.simp.SimpMessageHeaderAccessor;
import org.springframework.messaging.simp.SimpMessageType;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.ChannelInterceptor;
import org.springframework.messaging.support.MessageHeaderAccessor;
import org.springframework.security.authentication.AbstractAuthenticationToken;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtException;

/**
 * The only gate for client frames, deny by default: CONNECT with a valid token, SUBSCRIBE to the own queue and nothing
 * else, SEND only to renew the token. Clients can therefore never publish to a destination or read another's.
 */
class StompAccessInterceptor implements ChannelInterceptor {
    static final String QUEUE = "/user/queue/events";
    static final String REFRESH = "/app/session.refresh";

    private final JwtDecoder decoder;
    private final Converter<Jwt, AbstractAuthenticationToken> converter;
    private final RealtimeSessions sessions;
    private final Shards shards;

    StompAccessInterceptor(JwtDecoder decoder, Converter<Jwt, AbstractAuthenticationToken> converter, RealtimeSessions sessions, Shards shards) {
        this.shards = shards;
        this.decoder = decoder;
        this.converter = converter;
        this.sessions = sessions;
    }

    @Override
    public Message<?> preSend(Message<?> message, MessageChannel channel) {
        // Frames have no request filter: authorities and memberships are read from the primary shard.
        return shards.onPrimary(() -> accept(message));
    }

    private Message<?> accept(Message<?> message) {
        StompHeaderAccessor frame = MessageHeaderAccessor.getAccessor(message, StompHeaderAccessor.class);
        if (frame == null || frame.getCommand() == null) return message;
        try {
            switch (frame.getCommand()) {
                case CONNECT, STOMP -> {
                    var authentication = authenticate(frame);
                    sessions.authenticate(frame.getSessionId(), authentication);
                    frame.setUser(authentication);
                }
                case SUBSCRIBE -> {
                    sessions.requireAuthenticated(frame.getSessionId());
                    if (!QUEUE.equals(frame.getDestination())) throw denied("forbidden");
                }
                case SEND -> {
                    if (!REFRESH.equals(frame.getDestination())) throw denied("forbidden");
                    sessions.refresh(frame.getSessionId(), authenticate(frame));
                    return null;
                }
                case UNSUBSCRIBE, DISCONNECT, ACK, NACK -> { }
                default -> throw denied("forbidden");
            }
        } catch (ApiException e) {
            throw new MessageDeliveryException(message, e.code());
        }
        return message;
    }

    static void send(SimpMessagingTemplate template, String sessionId, String user, Object payload) {
        SimpMessageHeaderAccessor headers = SimpMessageHeaderAccessor.create(SimpMessageType.MESSAGE);
        headers.setSessionId(sessionId);
        headers.setLeaveMutable(true);
        template.convertAndSendToUser(user, "/queue/events", payload, headers.getMessageHeaders());
    }

    private AbstractAuthenticationToken authenticate(StompHeaderAccessor frame) {
        // Taken off the frame at once: Spring prints the headers of a refused frame, and a token must never reach a log.
        String header = frame.getFirstNativeHeader("Authorization");
        frame.removeNativeHeader("Authorization");
        if (header == null || !header.startsWith("Bearer ")) throw denied("unauthorized");
        try {
            return converter.convert(decoder.decode(header.substring("Bearer ".length())));
        } catch (JwtException e) {
            throw denied("unauthorized");
        }
    }

    private ApiException denied(String code) {
        sessions.reject(code);
        return new ApiException(org.springframework.http.HttpStatus.FORBIDDEN, code, "Access denied");
    }
}
