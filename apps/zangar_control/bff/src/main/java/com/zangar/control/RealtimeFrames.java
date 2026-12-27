package com.zangar.control;

import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Pattern;
import org.springframework.messaging.Message;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.stomp.StompDecoder;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.MessageHeaderAccessor;

/**
 * The browser's side of the protocol (ADR-021), deny by default. Frames are never passed on as received: each one is
 * written again with the few allowed headers, so nothing the page adds (an Authorization header above all) goes upstream.
 */
final class RealtimeFrames {
    static final String QUEUE = "/user/queue/events";
    static final String HEARTBEAT = "\n";

    enum Kind { CONNECT, OTHER, HEARTBEAT }

    record Frame(Kind kind, String text) {}

    private static final Pattern VERSIONS = Pattern.compile("[0-9.,]{1,32}");
    private static final Pattern BEATS = Pattern.compile("[0-9]{1,7},[0-9]{1,7}");
    private static final Pattern ID = Pattern.compile("[A-Za-z0-9_-]{1,64}");

    private RealtimeFrames() {}

    /** The frames of one socket message; {@link IllegalArgumentException} for anything outside the protocol. */
    static List<Frame> parse(String message) {
        ByteBuffer buffer = ByteBuffer.wrap(message.getBytes(StandardCharsets.UTF_8));
        List<Message<byte[]>> decoded;
        try {
            decoded = new StompDecoder().decode(buffer);
        } catch (RuntimeException malformed) {
            throw refused();
        }
        if (decoded.isEmpty() || buffer.hasRemaining()) throw refused();
        List<Frame> frames = new ArrayList<>();
        for (Message<byte[]> one : decoded) frames.add(frame(one));
        return frames;
    }

    private static Frame frame(Message<byte[]> message) {
        StompHeaderAccessor headers = MessageHeaderAccessor.getAccessor(message, StompHeaderAccessor.class);
        if (headers == null || message.getPayload().length > 1) throw refused();
        StompCommand command = headers.getCommand();
        if (command == null) return new Frame(Kind.HEARTBEAT, HEARTBEAT);
        if (message.getPayload().length != 0 && command != StompCommand.SEND) {
            // A heartbeat is the only thing that may look like a body.
            throw refused();
        }
        return switch (command) {
            case CONNECT, STOMP -> new Frame(Kind.CONNECT, "CONNECT\n"
                    + header(headers, "accept-version", VERSIONS) + header(headers, "heart-beat", BEATS));
            case SUBSCRIBE -> {
                if (!QUEUE.equals(headers.getFirstNativeHeader("destination"))) throw refused();
                yield other("SUBSCRIBE\ndestination:" + QUEUE + "\n" + header(headers, "id", ID));
            }
            case UNSUBSCRIBE -> other("UNSUBSCRIBE\n" + header(headers, "id", ID));
            case DISCONNECT -> other("DISCONNECT\n" + header(headers, "receipt", ID));
            default -> throw refused();
        };
    }

    /** Ends a CONNECT built by {@link #parse} with the server-held token. */
    static String connect(Frame connect, String token) {
        return connect.text() + authorization(token) + "\n\0";
    }

    static String refresh(String token) {
        return "SEND\ndestination:/app/session.refresh\n" + authorization(token) + "content-length:0\n\n\0";
    }

    private static String authorization(String token) {
        if (token.indexOf('\n') >= 0 || token.indexOf('\r') >= 0 || token.indexOf('\0') >= 0) throw refused();
        return "Authorization:Bearer " + token + "\n";
    }

    private static Frame other(String headers) {
        return new Frame(Kind.OTHER, headers + "\n\0");
    }

    private static String header(StompHeaderAccessor headers, String name, Pattern allowed) {
        String value = headers.getFirstNativeHeader(name);
        if (value == null) return "";
        if (!allowed.matcher(value).matches()) throw refused();
        return name + ":" + value + "\n";
    }

    private static IllegalArgumentException refused() {
        return new IllegalArgumentException("Frame outside the protocol");
    }
}
