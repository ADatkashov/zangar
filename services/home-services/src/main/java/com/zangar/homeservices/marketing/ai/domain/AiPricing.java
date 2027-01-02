package com.zangar.homeservices.marketing.ai.domain;

import java.util.Map;

/** Price per model that can answer in this environment, from configuration. */
public interface AiPricing {
    Map<String, AiBudget.Price> prices();
}
