package com.zangar.homeservices.marketing.ai.application;

import com.zangar.homeservices.marketing.ai.infrastructure.AiAssistantRepository;
import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.web.ApiException;
import org.junit.jupiter.api.Test;
import org.springframework.mock.env.MockEnvironment;
import tools.jackson.databind.ObjectMapper;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;

class AiMockProdTest {
    @Test
    void prodNeverDraftsWithTheMockEvenWithTheFlagOn() {
        var prod = new MockEnvironment();
        prod.setActiveProfiles("prod");
        var repository = mock(AiAssistantRepository.class);
        var campaigns = mock(CampaignService.class);
        var service = new AiMarketingService(repository, mock(AiSettingsService.class), mock(MarketingFlags.class), campaigns,
                new ObjectMapper(), prod);
        assertThrows(ApiException.class, () -> service.plan("operator", "brief"));
        verifyNoInteractions(repository, campaigns);
    }
}
