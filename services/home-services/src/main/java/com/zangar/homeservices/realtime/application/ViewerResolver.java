package com.zangar.homeservices.realtime.application;

import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Membership;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.realtime.domain.Viewer;
import com.zangar.homeservices.shared.Shards;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import com.zangar.homeservices.web.ApiException;
import java.util.Collection;
import java.util.Optional;
import java.util.Set;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

/** Token + current memberships to {@link Viewer}. The same rules as REST: the role of the calling app, nothing else. */
@Component
public class ViewerResolver {
    private final PartnerAccess partners;
    private final SpecialistAccess specialists;
    private final OperatorDirectory operators;

    private final Shards shards;

    ViewerResolver(PartnerAccess partners, SpecialistAccess specialists, OperatorDirectory operators, Shards shards) {
        this.shards = shards;
        this.partners = partners;
        this.specialists = specialists;
        this.operators = operators;
    }

    /** 403 when the token's app and roles do not allow a realtime session. */
    public Viewer resolve(Authentication authentication) {
        return shards.onPrimary(() -> onPrimary(authentication));
    }

    private Viewer onPrimary(Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof Jwt jwt)) throw forbidden();
        Set<String> roles = names(authentication.getAuthorities());
        String subject = jwt.getSubject();
        String client = Optional.ofNullable(jwt.getClaimAsString("azp")).orElse("");
        return switch (client) {
            case "zangar-client" -> {
                require(roles, "ROLE_consumer");
                yield Viewer.client(subject);
            }
            case "zangar-pro" -> {
                require(roles, "ROLE_pro");
                // The specialist row lives on the shard of the company's city.
                yield Viewer.pro(subject, shards.each(() -> specialists.linked(subject)
                                .filter(s -> s.active() && !s.restricted()).map(s -> s.id()).orElse(null))
                        .stream().filter(java.util.Objects::nonNull).findFirst().orElse(null));
            }
            case "zangar-business" -> business(subject, roles);
            case "zangar-control", "zangar-control-web" -> {
                require(roles, "ROLE_control");
                if (jwt.getAudience() == null || !jwt.getAudience().contains("zangar-control-api")) throw forbidden();
                yield Viewer.control(subject, operators.roleOf(subject)
                        .map(r -> r.permissions().stream().map(Enum::name).collect(Collectors.toSet())).orElse(Set.of()));
            }
            default -> throw forbidden();
        };
    }

    private Viewer business(String subject, Set<String> roles) {
        if (!roles.contains("ROLE_business")) {
            // An applicant follows only their own application.
            require(roles, "ROLE_business_applicant");
            return Viewer.business(subject, null, false, null);
        }
        try {
            Membership m = partners.membership(subject);
            if (!PartnerAccess.allows(m.role(), Permission.BOOKINGS_READ)) return Viewer.business(subject, null, false, null);
            boolean wide = PartnerAccess.allows(m.role(), Permission.BOOKINGS_READ_ALL);
            return Viewer.business(subject, m.partnerId(), wide, partners.memberSpecialist(subject).orElse(null));
        } catch (ApiException notLinked) {
            return Viewer.business(subject, null, false, null);
        }
    }

    private static Set<String> names(Collection<? extends GrantedAuthority> authorities) {
        return authorities.stream().map(GrantedAuthority::getAuthority).collect(Collectors.toSet());
    }

    private static void require(Set<String> roles, String role) {
        if (!roles.contains(role)) throw forbidden();
    }

    private static ApiException forbidden() {
        return new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied");
    }
}
