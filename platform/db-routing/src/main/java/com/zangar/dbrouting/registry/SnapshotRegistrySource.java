package com.zangar.dbrouting.registry;

import com.zangar.dbrouting.RoutingException;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.Duration;
import java.util.function.Supplier;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Registry for domain services: a signed snapshot from a file or an HTTP endpoint, no platform database.
 * With a last-known-good file, a process that restarts while the endpoint is down starts from the last
 * verified snapshot; afterwards a failed fetch is reported so {@link CachedRegistry} keeps what it has.
 */
public final class SnapshotRegistrySource implements RegistrySource {
    private static final Logger LOG = LoggerFactory.getLogger(SnapshotRegistrySource.class);

    private final Supplier<String> fetcher;
    private final SnapshotCodec codec;
    private final Path lastKnownGood;
    private volatile boolean loaded;

    private SnapshotRegistrySource(Supplier<String> fetcher, SnapshotCodec codec, Path lastKnownGood) {
        this.fetcher = fetcher;
        this.codec = codec;
        this.lastKnownGood = lastKnownGood;
    }

    public static SnapshotRegistrySource file(Path file, SnapshotCodec codec) {
        return new SnapshotRegistrySource(() -> read(file), codec, null);
    }

    /** {@code lastKnownGood} may be null. */
    public static SnapshotRegistrySource http(URI uri, Duration timeout, SnapshotCodec codec, Path lastKnownGood) {
        HttpClient client = HttpClient.newBuilder().connectTimeout(timeout).build();
        HttpRequest request = HttpRequest.newBuilder(uri).timeout(timeout).GET().build();
        return new SnapshotRegistrySource(() -> {
            try {
                HttpResponse<String> response = client.send(request, HttpResponse.BodyHandlers.ofString());
                if (response.statusCode() != 200) {
                    throw new RoutingException("registry endpoint answered " + response.statusCode());
                }
                return response.body();
            } catch (IOException e) {
                throw new UncheckedIOException(e);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                throw new RoutingException("interrupted while fetching the registry", e);
            }
        }, codec, lastKnownGood);
    }

    @Override
    public RegistrySnapshot load() {
        try {
            String document = fetcher.get();
            RegistrySnapshot snapshot = codec.decode(document);
            remember(snapshot, document);
            loaded = true;
            return snapshot;
        } catch (RuntimeException e) {
            if (loaded || lastKnownGood == null || !Files.exists(lastKnownGood)) {
                throw e;
            }
            LOG.warn("registry fetch failed, starting from the last known good snapshot: {}", e.toString());
            RegistrySnapshot fallback = codec.decode(read(lastKnownGood));
            // From now on a failed fetch is reported, so the cache's staleness limit applies to the fallback.
            loaded = true;
            return fallback;
        }
    }

    private void remember(RegistrySnapshot snapshot, String document) {
        if (lastKnownGood == null) {
            return;
        }
        try {
            if (Files.exists(lastKnownGood) && storedVersion() > snapshot.version()) {
                return;
            }
            Path temporary = lastKnownGood.resolveSibling(lastKnownGood.getFileName() + ".tmp");
            Files.writeString(temporary, document);
            Files.move(temporary, lastKnownGood, StandardCopyOption.ATOMIC_MOVE);
        } catch (IOException | RuntimeException e) {
            LOG.warn("could not store the last known good snapshot: {}", e.toString());
        }
    }

    /** A stored copy that no longer verifies is replaceable. */
    private long storedVersion() {
        try {
            return codec.decode(read(lastKnownGood)).version();
        } catch (RuntimeException e) {
            LOG.warn("replacing an unreadable last known good snapshot: {}", e.toString());
            return Long.MIN_VALUE;
        }
    }

    private static String read(Path file) {
        try {
            return Files.readString(file);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }
}
