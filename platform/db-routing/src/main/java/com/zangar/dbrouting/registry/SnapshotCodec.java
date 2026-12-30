package com.zangar.dbrouting.registry;

import com.zangar.dbrouting.RoutingException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import tools.jackson.databind.json.JsonMapper;

/**
 * Signed JSON form of a snapshot: {@code {"payload": "<snapshot json>", "signature": "<hmac-sha256 hex>"}}.
 * The platform owner exports it (optionally for one domain only); domain services verify it.
 */
public final class SnapshotCodec {
    private static final JsonMapper JSON = JsonMapper.builder().build();
    private final SecretKeySpec key;

    private record Envelope(String payload, String signature) { }

    public SnapshotCodec(String signingKey) {
        if (signingKey == null || signingKey.length() < 32) {
            throw new RoutingException("snapshot signing key must be at least 32 characters");
        }
        this.key = new SecretKeySpec(signingKey.getBytes(StandardCharsets.UTF_8), "HmacSHA256");
    }

    /** Keeps only one domain's shards and routes, so a domain service learns nothing about the others. */
    public static RegistrySnapshot forDomain(RegistrySnapshot full, String domain) {
        var shards = full.shards().stream().filter(s -> s.domain().equals(domain)).toList();
        Set<UUID> ids = shards.stream().map(RegistrySnapshot.PhysicalShard::id).collect(Collectors.toSet());
        return new RegistrySnapshot(full.version(), shards, full.routes().stream()
                .filter(r -> r.domain().equals(domain) && ids.contains(r.physicalShardId())).toList(), full.expiresAt());
    }

    public String encode(RegistrySnapshot snapshot) {
        String payload = JSON.writeValueAsString(snapshot);
        return JSON.writeValueAsString(new Envelope(payload, HexFormat.of().formatHex(mac(payload))));
    }

    public RegistrySnapshot decode(String document) {
        Envelope envelope = JSON.readValue(document, Envelope.class);
        if (envelope.payload() == null || envelope.signature() == null || !MessageDigest.isEqual(
                mac(envelope.payload()), HexFormat.of().parseHex(envelope.signature()))) {
            throw new RoutingException("registry snapshot signature mismatch");
        }
        return JSON.readValue(envelope.payload(), RegistrySnapshot.class);
    }

    private byte[] mac(String payload) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(key);
            return mac.doFinal(payload.getBytes(StandardCharsets.UTF_8));
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException(e);
        }
    }
}
