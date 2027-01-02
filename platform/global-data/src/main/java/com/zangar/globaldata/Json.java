package com.zangar.globaldata;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.TreeSet;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

public final class Json {
    public static final JsonMapper MAPPER = JsonMapper.builder().build();

    private Json() { }

    public static JsonNode parse(String json) {
        return MAPPER.readTree(json);
    }

    /** Digest of what an event says, independent of JSON key order (jsonb does not preserve it). */
    public static String digest(Envelope event) {
        String content = String.join("\n", event.type(), Integer.toString(event.schemaVersion()),
                event.aggregateType(), event.aggregateId(), Long.toString(event.version()),
                Boolean.toString(event.deleted()), canonical(event.payload()));
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(content.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    private static String canonical(JsonNode node) {
        StringBuilder out = new StringBuilder();
        if (node.isObject()) {
            out.append('{');
            new TreeSet<>(node.propertyNames()).forEach(name -> out.append(MAPPER.writeValueAsString(name))
                    .append(':').append(canonical(node.get(name))).append(','));
            return out.append('}').toString();
        }
        if (node.isArray()) {
            out.append('[');
            node.forEach(item -> out.append(canonical(item)).append(','));
            return out.append(']').toString();
        }
        return node.isNumber() ? node.decimalValue().stripTrailingZeros().toPlainString() : node.toString();
    }
}
