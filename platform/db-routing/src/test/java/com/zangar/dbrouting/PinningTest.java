package com.zangar.dbrouting;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.dbrouting.routing.Access;
import com.zangar.dbrouting.routing.ResolvedShard;
import com.zangar.dbrouting.routing.RouteContext;
import com.zangar.dbrouting.routing.RouteKey;
import com.zangar.dbrouting.routing.RoutingDataSource;
import java.util.UUID;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.EnableTransactionManagement;
import org.springframework.transaction.annotation.Transactional;

class PinningTest {
    private static Cluster cluster;
    private static Cluster.Instance app;
    private static AnnotationConfigApplicationContext spring;

    static class Bookings {
        private final JdbcTemplate jdbc;

        Bookings(JdbcTemplate jdbc) { this.jdbc = jdbc; }

        @Transactional
        public void bookThen(UUID city, Runnable next) {
            jdbc.update("INSERT INTO booking (id, city_id, note) VALUES (?, ?, 'tx')", UUID.randomUUID(), city);
            next.run();
        }
    }

    @EnableTransactionManagement
    static class Config { }

    @BeforeAll
    static void start() {
        cluster = Cluster.get();
        app = cluster.instance();
        spring = new AnnotationConfigApplicationContext();
        spring.register(Config.class);
        RoutingDataSource routing = app.dataSource;
        spring.registerBean(PlatformTransactionManager.class, () -> new DataSourceTransactionManager(routing));
        spring.registerBean(Bookings.class, () -> new Bookings(new JdbcTemplate(routing)));
        spring.refresh();
    }

    @AfterAll
    static void stop() {
        spring.close();
        app.close();
    }

    @Test
    void transactionalWorkStaysOnThePinnedShardAndRollsBack() {
        RouteKey first = cluster.newRoute("home-1");
        RouteKey second = cluster.newRoute("home-2");
        ResolvedShard a = app.router.resolve(first, Access.WRITE);
        ResolvedShard b = app.router.resolve(second, Access.WRITE);
        Bookings bookings = spring.getBean(Bookings.class);

        assertThatThrownBy(() -> RouteContext.run(a, () -> bookings.bookThen(first.cityId(),
                () -> RouteContext.run(b, () -> { }))))
                .isInstanceOf(RoutingException.RouteContextViolation.class);
        assertThat(cluster.count("home-1", "booking", first.cityId())).isZero();
        assertThat(RouteContext.bound()).isFalse();

        RouteContext.run(a, () -> bookings.bookThen(first.cityId(), () -> RouteContext.run(a, () -> { })));
        assertThat(cluster.count("home-1", "booking", first.cityId())).isOne();
        assertThat(cluster.count("home-2", "booking", first.cityId())).isZero();
        assertThat(RouteContext.bound()).isFalse();
    }

    @Test
    void executorRefusesAnotherKeyInsideItsTransaction() {
        RouteKey first = cluster.newRoute("home-1");
        RouteKey second = cluster.newRoute("home-2");
        assertThatThrownBy(() -> app.executor.write(first, () -> {
            app.book(first, "joined");
            return app.book(second, "switch");
        })).isInstanceOf(RoutingException.RouteContextViolation.class);
        assertThat(cluster.count("home-1", "booking", first.cityId())).isZero();
        assertThat(cluster.count("home-2", "booking", second.cityId())).isZero();
    }

    @Test
    void asyncTasksCarryTheRouteOnlyWhenWrapped() throws Exception {
        RouteKey key = cluster.newRoute("home-2");
        ResolvedShard route = app.router.resolve(key, Access.READ);
        try (var executor = Executors.newSingleThreadExecutor()) {
            assertThatThrownBy(() -> executor.submit(RouteContext::required).get())
                    .isInstanceOf(ExecutionException.class)
                    .hasCauseInstanceOf(RoutingException.RouteContextViolation.class);
            var wrapped = RouteContext.call(route, () -> RouteContext.wrap(() -> RouteContext.required().key()));
            assertThat(executor.submit(wrapped).get()).isEqualTo(key);
            assertThat(executor.submit(RouteContext::bound).get()).isFalse();
        }
        assertThatThrownBy(() -> app.jdbc.queryForObject("SELECT 1", Integer.class))
                .isInstanceOf(RoutingException.RouteContextViolation.class);
    }
}
