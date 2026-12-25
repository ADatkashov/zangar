package com.zangar.homeservices.marketing.ai.application;

import com.zangar.homeservices.marketing.ai.domain.AiProvider;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;

/**
 * Provider-neutral entry point: size limit, circuit breaker, bounded retry with exponential backoff, fallback provider.
 * It never runs inside a database transaction (callers must not hold one) and never throws provider text to users.
 * Budget enforcement is the caller's job (see {@link AiBudget}) so that it is atomic with usage recording.
 */
public final class AiGateway {
    public interface Sleeper {
        void sleep(Duration d) throws InterruptedException;
    }

    public record Outcome(AiProvider.Result result, int attempts, boolean usedFallback) {}

    public static final class AiUnavailableException extends Exception {
        public AiUnavailableException(String message) {
            super(message);
        }
    }

    private final List<AiProvider> providers; // primary first, optional fallback after
    private final int maxInputChars;
    private final int maxAttempts;
    private final Duration baseBackoff;
    private final int breakerThreshold;
    private final Duration breakerOpenFor;
    private final Clock clock;
    private final Sleeper sleeper;
    private int consecutiveFailures;
    private Instant openUntil = Instant.MIN;

    public AiGateway(List<AiProvider> providers, int maxInputChars, int maxAttempts, Duration baseBackoff,
                     int breakerThreshold, Duration breakerOpenFor, Clock clock, Sleeper sleeper) {
        if (providers.isEmpty()) throw new IllegalArgumentException("at least one provider");
        this.providers = List.copyOf(providers);
        this.maxInputChars = maxInputChars;
        this.maxAttempts = Math.max(1, maxAttempts);
        this.baseBackoff = baseBackoff;
        this.breakerThreshold = Math.max(1, breakerThreshold);
        this.breakerOpenFor = breakerOpenFor;
        this.clock = clock;
        this.sleeper = sleeper;
    }

    public synchronized boolean breakerOpen() {
        return clock.instant().isBefore(openUntil);
    }

    public Outcome call(AiProvider.Request request) throws AiUnavailableException {
        if (request.system().length() + request.user().length() > maxInputChars) {
            throw new IllegalArgumentException("AI request is too large");
        }
        boolean primaryAllowed = !breakerOpen();
        for (int p = 0; p < providers.size(); p++) {
            if (p == 0 && !primaryAllowed) continue;
            AiProvider provider = providers.get(p);
            for (int attempt = 1; attempt <= maxAttempts; attempt++) {
                try {
                    AiProvider.Result r = provider.complete(request);
                    if (p == 0) onSuccess();
                    return new Outcome(r, attempt, p > 0);
                } catch (AiProvider.AiProviderException e) {
                    if (p == 0) onFailure();
                    if (!e.retryable() || attempt == maxAttempts) break;
                    try {
                        sleeper.sleep(baseBackoff.multipliedBy(1L << (attempt - 1)));
                    } catch (InterruptedException ie) {
                        Thread.currentThread().interrupt();
                        throw new AiUnavailableException("interrupted");
                    }
                }
            }
        }
        throw new AiUnavailableException("AI provider unavailable");
    }

    private synchronized void onSuccess() {
        consecutiveFailures = 0;
    }

    private synchronized void onFailure() {
        if (++consecutiveFailures >= breakerThreshold) {
            openUntil = clock.instant().plus(breakerOpenFor);
            consecutiveFailures = 0;
        }
    }
}
