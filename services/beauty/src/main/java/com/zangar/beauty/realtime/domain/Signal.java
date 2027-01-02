package com.zangar.beauty.realtime.domain;

import java.time.OffsetDateTime;
import java.util.UUID;

/** "Something changed": the app re-reads the appointment over REST. No personal data travels here. */
public record Signal(long id, String topic, String action, UUID appointmentId, OffsetDateTime occurredAt) {}
