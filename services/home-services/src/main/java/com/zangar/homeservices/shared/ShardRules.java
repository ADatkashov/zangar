package com.zangar.homeservices.shared;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;
import org.springframework.core.io.ClassPathResource;

/**
 * How every endpoint finds its shard: one line per mapping in {@code routing/endpoints.txt}. A mapping without a line
 * gets no shard once several exist, and {@code ShardRulesTest} fails.
 */
public final class ShardRules {
    static final String RESOURCE = "routing/endpoints.txt";

    public enum Kind {
        /** Company, person or global data; written on the primary only. */
        PRIMARY,
        /** The {@code city} request parameter, the default city without one. */
        CITY,
        /** The company of the signed-in partner member. */
        COMPANY,
        /** The company of the signed-in specialist. */
        PRO,
        /** The row named by a path variable: {@code id:<entity>:<variable>}. */
        ID,
        /** The row named by a request parameter, all shards' answers merged without it: {@code param:<entity>:<name>}. */
        PARAM,
        /** The row named by a field of the request body: {@code body:<entity>:<field>}. */
        BODY,
        /** The city named by a field of the request body: {@code bodycity:<field>}. */
        BODYCITY,
        /** Asked of every shard and merged: {@code fan[:<options>]}, see {@link ShardMerge}. */
        FAN,
        /** A report computed on the primary over the rows of every shard, see {@link ShardUnion}. */
        UNION,
        /** The payment named by the provider reference of a signed callback's body. */
        WEBHOOK,
        /** Repeated on every shard; returns nothing. */
        EACH,
        /** Not available while several shards exist. */
        REFUSE
    }

    public record Rule(Kind kind, String entity, String name, String options) { }

    private final Map<String, Rule> rules;

    private ShardRules(Map<String, Rule> rules) {
        this.rules = rules;
    }

    public static ShardRules load() {
        Map<String, Rule> rules = new LinkedHashMap<>();
        try (var reader = new BufferedReader(new InputStreamReader(
                new ClassPathResource(RESOURCE).getInputStream(), StandardCharsets.UTF_8))) {
            for (String line = reader.readLine(); line != null; line = reader.readLine()) {
                if (!line.isBlank() && !line.startsWith("#")) {
                    String[] parts = line.trim().split("\\s+");
                    if (rules.put(parts[0] + " " + parts[1], parse(parts[2])) != null) {
                        throw new IllegalStateException("endpoint classified twice: " + line);
                    }
                }
            }
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
        return new ShardRules(rules);
    }

    private static Rule parse(String text) {
        String[] parts = text.split(":", 2);
        Kind kind = Kind.valueOf(parts[0].toUpperCase(java.util.Locale.ROOT));
        String rest = parts.length > 1 ? parts[1] : "";
        return switch (kind) {
            case ID, PARAM, BODY -> {
                String[] target = rest.split(":", 3);
                yield new Rule(kind, target[0], target[1], target.length > 2 ? target[2] : "");
            }
            case BODYCITY -> new Rule(kind, null, rest, "");
            case FAN -> new Rule(kind, null, null, rest);
            default -> new Rule(kind, null, null, "");
        };
    }

    public Optional<Rule> of(String method, String pattern) {
        return Optional.ofNullable(rules.get(method + " " + pattern));
    }

    public Map<String, Rule> all() {
        return java.util.Collections.unmodifiableMap(rules);
    }
}
