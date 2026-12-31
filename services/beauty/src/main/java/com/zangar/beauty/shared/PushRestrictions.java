package com.zangar.beauty.shared;

import java.util.UUID;

/** Restrictions received from the global identity. There is an implementation only while the channel is on. */
public interface PushRestrictions {
    /** The person switched push off elsewhere, or the installation now belongs to someone else. */
    boolean blocks(String subject, String app, UUID deviceId);
}
