package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.infrastructure.FeatureFlagRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.Optional;
import org.junit.jupiter.api.Test;
import org.springframework.mock.env.MockEnvironment;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/** The only AI provider is the offline mock: a stored flag must not switch it on in production. */
class AiMockProdTest {
    @Test
    void prodKeepsTheAssistantOffEvenWithTheFlagStored() {
        var repository = mock(FeatureFlagRepository.class);
        when(repository.enabled(anyString())).thenReturn(Optional.of(true));
        var prod = new MockEnvironment();
        prod.setActiveProfiles("prod");
        var flags = new MarketingFlags(repository, prod);
        assertThrows(ApiException.class, () -> flags.require("marketing.ai"));
        assertTrue(flags.enabled("marketing.other"));
        assertTrue(new MarketingFlags(repository, new MockEnvironment()).enabled("marketing.ai"));
    }
}
