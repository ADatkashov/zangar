package com.zangar.platformcore.channel.api;

import com.zangar.globaldata.ChangeFeed;
import com.zangar.globaldata.Delivery;
import com.zangar.platformcore.channel.application.ChannelService;
import com.zangar.platformcore.security.ServiceClients;
import com.zangar.platformcore.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** The service-to-service side of the channel. The security chain has already accepted the calling client. */
@RestController
@RequestMapping("/internal/v1")
public class ChannelController {
    private final ChannelService channel;
    private final ServiceClients clients;

    ChannelController(ChannelService channel, ServiceClients clients) {
        this.channel = channel;
        this.clients = clients;
    }

    @PostMapping("/events")
    Delivery.Results receive(@AuthenticationPrincipal Jwt token, @RequestBody Delivery.Batch batch) {
        return channel.receive(domain(token), batch.events());
    }

    @GetMapping({"/streams/{stream}/changes", "/streams/{stream}/snapshot"})
    ChangeFeed.Page read(@AuthenticationPrincipal Jwt token, @PathVariable String stream,
            @RequestParam(defaultValue = "0") long after, @RequestParam(defaultValue = "100") int limit) {
        return channel.read(domain(token), stream, after, limit);
    }

    private String domain(Jwt token) {
        return clients.domainOf(token).orElseThrow(
                () -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
    }
}
