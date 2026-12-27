package com.zangar.homeservices.marketing.application.control;

import java.util.List;
import java.util.Map;
import java.util.UUID;

/** The Control marketing dashboard. */
public final class DashboardModels {
    private DashboardModels() {}

    public record Kpi(long value, long previous) {}

    public record Kpis(Kpi impressions, Kpi clicks, Kpi marketingOrders, Kpi promoUses, Long conversionBps, Long previousConversionBps) {}

    public record Point(String day, long impressions, long clicks, long orders) {}

    public record Source(String key, long orders) {}

    public record BannerRow(UUID id, String title, boolean hasImage, long impressions, long clicks, Long ctrBps) {}

    public record Activity(String at, String type, String title, String result) {}

    public record Dashboard(String from, String to, Kpis kpis, List<Point> series, List<Source> sources, List<BannerRow> banners,
                            List<Activity> activities, Map<String, String> definitions, List<OverviewModels.Unavailable> unavailable) {}
}
