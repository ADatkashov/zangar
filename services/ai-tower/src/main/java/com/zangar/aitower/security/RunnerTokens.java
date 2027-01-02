package com.zangar.aitower.security;

import java.util.Optional;

/** Lookup of runner tokens by hash; implemented by the registry. */
public interface RunnerTokens {
    Optional<Caller> byTokenHash(String tokenHash);
}
