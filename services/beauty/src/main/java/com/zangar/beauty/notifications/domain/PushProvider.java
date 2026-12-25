package com.zangar.beauty.notifications.domain;

import java.util.Map;

public interface PushProvider {
    enum Result { SENT, INVALID, RETRY, FAILED }
    Result send(String token, String locale, Map<String,String> data);
}
