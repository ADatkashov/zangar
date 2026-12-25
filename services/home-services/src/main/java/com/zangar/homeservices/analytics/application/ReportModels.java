package com.zangar.homeservices.analytics.application;

import java.util.List;
import java.util.Map;

/** Report preview and export. */
public final class ReportModels {
    private ReportModels() {}

    public record Metric(String key, long value, long previous) {}

    public record Point(String bucket, Map<String, Long> values) {}

    public record Preview(String type, String from, String to, String group, List<Metric> metrics, List<Point> series, Map<String, String> definitions) {}

    public record Export(String filename, List<String> header, List<List<Object>> rows, boolean truncated) {}
}
