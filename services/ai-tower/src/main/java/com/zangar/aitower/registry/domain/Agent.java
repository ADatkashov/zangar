package com.zangar.aitower.registry.domain;

import java.util.List;

/** A permanent member of the organisation. {@code id} never changes. */
public record Agent(String id, String displayName, String role, String department, int floor, String managerId,
                    String description, List<String> competencies, List<String> paths, List<String> tools,
                    String runtime, boolean paused, int instructionsVersion) {}
