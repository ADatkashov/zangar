package com.zangar.beauty.reports.application;

import com.zangar.beauty.reports.domain.PlatformAnalytics;
import com.zangar.beauty.shared.Shards;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import org.springframework.stereotype.Service;

/**
 * Control analytics over several shards. A city lives on one shard. Without a city every shard is read: days are
 * added up, each salon comes from its own shard, and a client of two shards is counted once.
 */
@Service
public class ShardedAnalytics {
    private final ReportService reports;
    private final Shards shards;

    ShardedAnalytics(ReportService reports, Shards shards) {
        this.reports = reports;
        this.shards = shards;
    }

    public PlatformAnalytics analytics(LocalDate from, LocalDate to, String city) {
        if (!shards.several()) {
            return reports.analytics(from, to, city);
        }
        if (city != null) {
            return shards.city(city, () -> reports.analytics(from, to, city));
        }
        return merged(shards.each(() -> reports.part(from, to)));
    }

    private static PlatformAnalytics merged(List<ReportService.Part> parts) {
        Set<String> clients = new HashSet<>();
        Set<String> returning = new HashSet<>();
        for (var part : parts) {
            for (var client : part.clients()) {
                clients.add(client.subject());
                if (client.returning()) {
                    returning.add(client.subject());
                }
            }
        }
        Map<LocalDate, PlatformAnalytics.Day> days = new TreeMap<>();
        parts.forEach(part -> part.figures().days().forEach(day -> days.merge(day.date(), day, ShardedAnalytics::sum)));
        var salons = parts.stream().flatMap(part -> part.figures().topSalons().stream())
                .sorted(Comparator.comparingLong(PlatformAnalytics.Salon::completed).reversed()
                        .thenComparing(Comparator.comparingLong(PlatformAnalytics.Salon::appointments).reversed())
                        .thenComparing(PlatformAnalytics.Salon::name)
                        .thenComparing(salon -> salon.partnerId().toString()))
                .limit(ReportService.TOP_SALONS).toList();
        var first = parts.getFirst().figures();
        return new PlatformAnalytics(first.from(), first.to(), null, first.currency(), clients.size(), returning.size(),
                List.copyOf(days.values()), salons);
    }

    private static PlatformAnalytics.Day sum(PlatformAnalytics.Day a, PlatformAnalytics.Day b) {
        return new PlatformAnalytics.Day(a.date(), a.appointments() + b.appointments(), a.completed() + b.completed(),
                a.cancelled() + b.cancelled(), a.declined() + b.declined(), a.noShow() + b.noShow(),
                a.receivedTenge() + b.receivedTenge());
    }
}
