package com.zangar.beauty.catalog.domain;

import java.util.UUID;

public record GalleryView(UUID id, String url, String revision, int order, boolean available) {}
