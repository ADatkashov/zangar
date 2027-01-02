package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.catalog.infrastructure.OfferCatalogRepository;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.FutureTask;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;

class OfferCatalogServiceTest {
    private final OfferCatalogRepository repo = mock(OfferCatalogRepository.class);
    private final OfferCatalogService service = new OfferCatalogService(repo, null);

    @Test void sharesOnlyOverlappingReadsWithTheSameKey() throws Exception {
        var started = new CountDownLatch(1);
        var release = new CountDownLatch(1);
        when(repo.activeOffers("almaty", null)).thenAnswer(call -> {
            started.countDown();
            if (!release.await(10, TimeUnit.SECONDS)) throw new AssertionError("read blocked");
            return List.of();
        });
        var first = new FutureTask<>(() -> service.services("almaty", null));
        Thread.ofPlatform().start(first);
        try {
            assertThat(started.await(5, TimeUnit.SECONDS)).isTrue();
            UUID category = UUID.randomUUID();
            service.services("almaty", category);
            service.services("astana", null);
            verify(repo).activeOffers("almaty", category);
            verify(repo).activeOffers("astana", null);
            var second = new FutureTask<>(() -> service.services("almaty", null));
            Thread follower = Thread.ofPlatform().start(second);
            long end = System.nanoTime() + TimeUnit.SECONDS.toNanos(2);
            while (follower.getState() != Thread.State.TIMED_WAITING && System.nanoTime() < end) Thread.sleep(2);
            assertThat(follower.getState()).isEqualTo(Thread.State.TIMED_WAITING);
            release.countDown();
            assertThat(second.get(5, TimeUnit.SECONDS)).isEqualTo(first.get(5, TimeUnit.SECONDS));
            verify(repo, times(1)).activeOffers("almaty", null);
            service.services("almaty", null);
            verify(repo, times(2)).activeOffers("almaty", null);
        } finally {
            release.countDown();
        }
    }

    @Test void timedOutLeaderReleasesKeyWithoutRetrying() {
        when(repo.activeOffers("almaty", null))
                .thenThrow(new org.springframework.dao.QueryTimeoutException("private-driver-message"))
                .thenReturn(List.of());
        assertThatThrownBy(() -> service.services("almaty", null))
                .isInstanceOfSatisfying(com.zangar.homeservices.web.ApiException.class, failure -> {
                    assertThat(failure.status()).isEqualTo(org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE);
                    assertThat(failure.code()).isEqualTo("catalog_busy");
                    assertThat(failure.getMessage()).doesNotContain("private-driver-message");
                });
        verify(repo, times(1)).activeOffers("almaty", null);
        assertThat(service.services("almaty", null)).isEmpty();
        verify(repo, times(2)).activeOffers("almaty", null);
    }

    @Test void failuresDoNotPoisonTheNextRead() {
        when(repo.activeOffers("almaty", null)).thenThrow(new IllegalStateException()).thenReturn(List.of());
        assertThatThrownBy(() -> service.services("almaty", null)).isInstanceOf(IllegalStateException.class);
        assertThat(service.services("almaty", null)).isEmpty();
    }
}
