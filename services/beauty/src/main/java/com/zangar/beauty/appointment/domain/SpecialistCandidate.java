package com.zangar.beauty.appointment.domain;

import java.util.UUID;

public record SpecialistCandidate(UUID id, String name, boolean active, boolean available) {}
