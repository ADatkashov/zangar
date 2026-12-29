package com.zangar.dbrouting;

import java.util.function.Function;

/** Turns a secret reference stored in the registry into its value. The registry never holds values. */
@FunctionalInterface
public interface SecretResolver {
    String resolve(String reference);

    /** Resolves {@code env:NAME} references from the process environment. */
    static SecretResolver environment() {
        return from(System::getenv);
    }

    static SecretResolver from(Function<String, String> lookup) {
        return reference -> {
            if (!reference.startsWith("env:")) {
                throw new RoutingException("unsupported secret reference scheme: " + reference);
            }
            String value = lookup.apply(reference.substring(4));
            if (value == null || value.isEmpty()) {
                throw new RoutingException("secret reference is not set: " + reference);
            }
            return value;
        };
    }
}
