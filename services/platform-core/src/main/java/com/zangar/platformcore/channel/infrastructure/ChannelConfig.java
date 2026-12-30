package com.zangar.platformcore.channel.infrastructure;

import com.zangar.globaldata.hub.InboundHandler;
import com.zangar.globaldata.hub.Inbox;
import com.zangar.globaldata.hub.StateStreams;
import io.micrometer.core.instrument.MeterRegistry;
import java.util.List;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.support.TransactionTemplate;

@Configuration
public class ChannelConfig {
    @Bean
    StateStreams stateStreams(JdbcTemplate jdbc) {
        return new StateStreams(jdbc);
    }

    @Bean
    Inbox inbox(JdbcTemplate jdbc, TransactionTemplate transaction, List<InboundHandler> handlers,
            MeterRegistry meters) {
        return new Inbox(jdbc, transaction, handlers, meters);
    }
}
