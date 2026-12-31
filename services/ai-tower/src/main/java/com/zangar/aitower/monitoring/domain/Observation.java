package com.zangar.aitower.monitoring.domain;

import java.time.Instant;

/** A fact reported from outside, with where and when it was seen. Never proof that an agent is managed. */
public record Observation(String subject, String source, String kind, String ref, String state, String summary,
                          Instant observedAt) {}
