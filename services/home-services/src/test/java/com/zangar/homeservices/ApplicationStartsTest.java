package com.zangar.homeservices;

import com.zangar.dbrouting.domain.DomainRouting;
import com.zaxxer.hikari.HikariDataSource;
import javax.sql.DataSource;
import org.junit.jupiter.api.Test;
import org.springframework.context.ApplicationContext;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
class ApplicationStartsTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired JdbcTemplate jdbc;

    @Test void migrationApplied() {
        assertThat(jdbc.queryForObject("select count(*) from service_metadata", Long.class)).isZero();
    }

    @Test void routingIsOffUnlessConfigured(@Autowired ApplicationContext context) {
        assertThat(context.getBeanNamesForType(DomainRouting.class)).isEmpty();
        assertThat(context.getBean(DataSource.class)).isInstanceOf(HikariDataSource.class);
    }
}
