package com.zangar.homeservices;

import com.zangar.homeservices.geo.domain.GeoProvider;
import com.zangar.homeservices.geo.domain.RouteProvider;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.ApplicationContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import static org.assertj.core.api.Assertions.assertThat;

/** With the kunde-maps URLs configured, exactly the kunde adapters are the Geo/Route providers (ADR-010). */
@SpringBootTest
class KundeProviderSelectionTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        r.add("zangar.geo.kunde-search-url", () -> "http://127.0.0.1:9");
        r.add("zangar.geo.kunde-routing-url", () -> "http://127.0.0.1:9");
    }

    @Autowired ApplicationContext context;
    @Autowired GeoProvider geo;
    @Autowired RouteProvider router;

    @Test void kundeProvidersAreSelected() {
        assertThat(geo.getClass().getSimpleName()).isEqualTo("KundeGeoProvider");
        assertThat(router.getClass().getSimpleName()).isEqualTo("KundeRouteProvider");
        assertThat(context.getBeansOfType(GeoProvider.class)).hasSize(1);
        assertThat(context.getBeansOfType(RouteProvider.class)).hasSize(1);
    }
}
