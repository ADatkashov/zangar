package com.zangar.homeservices.marketing.domain.providers;

import java.util.List;

/** A group of external integrations that reports its own configuration. */
public interface IntegrationCatalog {
    List<IntegrationInfo> integrations();
}
