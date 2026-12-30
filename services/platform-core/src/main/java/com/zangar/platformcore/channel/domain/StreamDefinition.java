package com.zangar.platformcore.channel.domain;

import java.util.Set;

/** A published stream and the domains that may read it. Each module declares its streams as beans. */
public record StreamDefinition(String name, Set<String> readers) { }
