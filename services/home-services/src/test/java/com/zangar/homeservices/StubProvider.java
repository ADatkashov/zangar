package com.zangar.homeservices;

import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.function.Function;

/** A local stand-in for an external provider. Provider tests never leave this machine. */
public final class StubProvider implements AutoCloseable {
    public record Seen(String method, String path, String query, java.util.Map<String, List<String>> headers, String body) {
        public String header(String name) {
            return headers.entrySet().stream().filter(e -> e.getKey().equalsIgnoreCase(name)).map(e -> e.getValue().getFirst())
                    .findFirst().orElse(null);
        }
    }

    public record Answer(int status, String body) {}

    public final List<Seen> seen = new java.util.concurrent.CopyOnWriteArrayList<>();
    public volatile Function<Seen, Answer> answers = s -> new Answer(200, "{}");
    private final HttpServer server;

    public StubProvider() {
        try {
            server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        } catch (IOException e) {
            throw new IllegalStateException(e);
        }
        server.createContext("/", exchange -> {
            var uri = exchange.getRequestURI();
            Seen request = new Seen(exchange.getRequestMethod(), uri.getPath(), uri.getRawQuery(),
                    new java.util.HashMap<>(exchange.getRequestHeaders()),
                    new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            seen.add(request);
            Answer answer = answers.apply(request);
            byte[] body = answer.body().getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(answer.status(), body.length == 0 ? -1 : body.length);
            exchange.getResponseBody().write(body);
            exchange.close();
        });
        server.start();
    }

    public String url() {
        return "http://127.0.0.1:" + server.getAddress().getPort();
    }

    public List<String> paths() {
        List<String> out = new ArrayList<>();
        seen.forEach(s -> out.add(s.method() + " " + s.path()));
        return out;
    }

    @Override
    public void close() {
        server.stop(0);
    }
}
