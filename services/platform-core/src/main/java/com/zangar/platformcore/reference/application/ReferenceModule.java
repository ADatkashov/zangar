package com.zangar.platformcore.reference.application;

import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.hub.InboundHandler;
import com.zangar.globaldata.hub.StateStreams;
import com.zangar.platformcore.channel.domain.StreamDefinition;
import com.zangar.platformcore.reference.infrastructure.ReferenceItemRepository;
import java.util.Set;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import tools.jackson.databind.node.JsonNodeFactory;

/**
 * The reference aggregate that proves the loop end to end, and the pattern a module follows: an inbound handler, a
 * stream definition and publications inside the handler's transaction. Off unless switched on; holds no personal data.
 */
@Configuration
@ConditionalOnProperty(name = "zangar.core.reference.enabled", havingValue = "true")
public class ReferenceModule {
    static final String STREAM = "reference";
    static final String STATE_TYPE = "reference.item.state";
    private static final Set<String> DOMAINS = Set.of("home", "beauty");

    @Bean
    StreamDefinition referenceStream() {
        return new StreamDefinition(STREAM, DOMAINS);
    }

    @Bean
    InboundHandler referenceItemChanged(ReferenceItemRepository items, StateStreams streams) {
        return new InboundHandler() {
            @Override
            public String type() {
                return "reference.item.changed";
            }

            @Override
            public Ordering ordering() {
                return Ordering.STATE;
            }

            @Override
            public Set<String> sources() {
                return DOMAINS;
            }

            @Override
            public void handle(Envelope event) {
                apply(event, items, streams);
            }
        };
    }

    private static void apply(Envelope event, ReferenceItemRepository items, StateStreams streams) {
        // Ids are unique only inside their domain.
        String id = event.source() + ":" + event.aggregateId();
        String label = event.deleted() ? null : event.payload().path("label").asString("");
        if (label != null && (label.isBlank() || label.length() > 200)) {
            throw new InboundHandler.Rejected("invalid_payload", false);
        }
        items.save(id, label);
        if (event.deleted()) {
            streams.erase(STREAM, STATE_TYPE, "item", id);
        } else {
            streams.publish(StateStreams.State.of(STREAM, STATE_TYPE, "item", id,
                    JsonNodeFactory.instance.objectNode().put("label", label)));
        }
    }
}
