package com.zangar.homeservices.notifications.domain;

/** People who are not members of this service but may register a device to receive what they opted in to. */
public interface AudienceDevices {
    boolean mayRegister(String subject, String app);
}
