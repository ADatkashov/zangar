package com.zangar.beauty.operators.domain;

import java.util.List;

/** The caller's own access; role is null and permissions are empty without an active assignment. */
public record OperatorMe(String subject, String role, boolean bootstrap, List<String> permissions) {}
