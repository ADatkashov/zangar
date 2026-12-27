package com.zangar.homeservices.realtime.application;

import com.zangar.homeservices.realtime.domain.RealtimeEvent;

/** Writes to one socket. */
public interface SignalSink {
    void send(String sessionId, String user, RealtimeEvent.Signal signal);
}
