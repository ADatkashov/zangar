package com.zangar.beauty.realtime.domain;

import java.util.List;

/**
 * @param cursor opaque; send it with the next request
 * @param reset  the gap is too large to replay: re-read every open screen
 */
public record SignalPage(List<Signal> events, String cursor, boolean reset) {}
