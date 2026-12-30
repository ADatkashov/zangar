package com.zangar.homeservices.operators.application;

import com.zangar.homeservices.operators.domain.OperatorRole;
import java.util.Arrays;
import java.util.List;
import org.springframework.stereotype.Service;

/** The operator roles and permissions exactly as the server enforces them. */
@Service
public class RoleCatalog {
    public record RoleView(String role, List<String> permissions) {}

    public List<RoleView> roles() {
        return Arrays.stream(OperatorRole.values())
                .map(r -> new RoleView(r.code(), r.permissions().stream().map(Enum::name).toList()))
                .toList();
    }
}
