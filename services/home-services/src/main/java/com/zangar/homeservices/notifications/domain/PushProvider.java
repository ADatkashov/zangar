package com.zangar.homeservices.notifications.domain;

import java.util.Map;

public interface PushProvider {
    enum Result { SENT, INVALID, RETRY, FAILED, SUPPRESSED }
    /** {@code data} carries routing only (ids); everything the user reads is in {@code content}. */
    Result send(String token, PushContent content, Map<String,String> data);
}
