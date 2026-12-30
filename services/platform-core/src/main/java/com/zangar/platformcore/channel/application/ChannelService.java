package com.zangar.platformcore.channel.application;

import com.zangar.globaldata.ChangeFeed;
import com.zangar.globaldata.Delivery;
import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.hub.Inbox;
import com.zangar.globaldata.hub.StateStreams;
import com.zangar.platformcore.channel.domain.StreamDefinition;
import com.zangar.platformcore.web.ApiException;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** What a domain service, already identified from its token, may do on the channel. */
@Service
public class ChannelService {
    private final Inbox inbox;
    private final StateStreams streams;
    private final Map<String, StreamDefinition> definitions;

    ChannelService(Inbox inbox, StateStreams streams, List<StreamDefinition> definitions) {
        this.inbox = inbox;
        this.streams = streams;
        this.definitions = definitions.stream()
                .collect(Collectors.toUnmodifiableMap(StreamDefinition::name, Function.identity()));
    }

    public Delivery.Results receive(String domain, List<Envelope> events) {
        if (events == null || events.size() > Delivery.MAX_BATCH
                || events.stream().anyMatch(java.util.Objects::isNull)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Request validation failed");
        }
        return new Delivery.Results(events.stream().map(event -> inbox.receive(domain, event)).toList());
    }

    public ChangeFeed.Page read(String domain, String stream, long after, int limit) {
        StreamDefinition definition = definitions.get(stream);
        // One answer for an unknown and a forbidden stream.
        if (definition == null || !definition.readers().contains(domain)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied");
        }
        return streams.read(stream, after, limit);
    }
}
