package com.zangar.platformcore.trust.application;

/** Which Control operator may read the central audit. */
@FunctionalInterface
public interface SecurityReaders {
    boolean allows(String subject);
}
