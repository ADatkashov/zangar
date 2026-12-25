package com.zangar.beauty.notifications.domain;

import java.util.List;

public record Feed(long unread, List<Item> items) {}
