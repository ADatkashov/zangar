package com.zangar.platformcore.security;

import java.util.Arrays;
import java.util.Map;
import java.util.Optional;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

/**
 * Which Identity client speaks for which domain: {@code ZANGAR_CORE_CLIENTS="client=domain,..."}. The domain of a
 * caller comes from its token only. Empty by default, so no service is accepted.
 */
@Component
public class ServiceClients {
    private static final Pattern ENTRY = Pattern.compile("([A-Za-z0-9_.-]{1,100})=([a-z][a-z0-9_-]{0,39})");
    private final Map<String, String> domains;

    public ServiceClients(@Value("${zangar.core.clients:}") String clients) {
        this.domains = Arrays.stream(clients.split(",")).map(String::trim).filter(entry -> !entry.isEmpty())
                .map(entry -> {
                    var match = ENTRY.matcher(entry);
                    // "platform" is the publisher's own source name; no client may claim it.
                    if (!match.matches() || match.group(2).equals("platform")) {
                        throw new IllegalStateException("zangar.core.clients must be client=domain pairs");
                    }
                    return match;
                }).collect(Collectors.toUnmodifiableMap(match -> match.group(1), match -> match.group(2)));
    }

    public Optional<String> domainOf(Jwt token) {
        String client = token.getClaimAsString("azp");
        return client == null ? Optional.empty() : Optional.ofNullable(domains.get(client));
    }
}
