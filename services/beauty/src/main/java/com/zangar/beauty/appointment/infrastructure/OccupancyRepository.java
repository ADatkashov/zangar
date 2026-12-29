package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.appointment.domain.Interval;
import com.zangar.beauty.appointment.domain.Occupancy;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Reads what occupies the masters of one or several salons, with a fixed number of queries. */
@Repository
public class OccupancyRepository {
    private final JdbcClient jdbc;

    private final SpecialistScheduleRepository schedules;

    OccupancyRepository(JdbcClient jdbc, SpecialistScheduleRepository schedules) {
        this.jdbc = jdbc;
        this.schedules = schedules;
    }

    private static final class Salon {
        private final List<UUID> masters = new ArrayList<>();
        private final Map<UUID, List<Interval>> busy = new HashMap<>();
        private final List<Interval> unassigned = new ArrayList<>();
    }

    /** Occupancy of every requested salon inside [from, to), ignoring one appointment being moved. */
    public Map<UUID, Occupancy> load(Collection<UUID> partnerIds, Instant from, Instant to, UUID excludeAppointmentId) {
        Map<UUID, Salon> salons = new LinkedHashMap<>();
        partnerIds.forEach(id -> salons.put(id, new Salon()));
        if (salons.isEmpty()) return Map.of();
        masters(salons);
        visits(salons, from, to, excludeAppointmentId);
        timeOff(salons, from, to);
        offHours(salons, from, to);
        Map<UUID, Occupancy> result = new HashMap<>();
        salons.forEach((id, salon) -> result.put(id, new Occupancy(salon.masters, salon.busy, salon.unassigned)));
        return result;
    }

    private void masters(Map<UUID, Salon> salons) {
        jdbc.sql("""
                        SELECT partner_id, id FROM specialist
                        WHERE partner_id IN (:partners) AND active AND available AND NOT restricted ORDER BY name, id
                        """)
                .param("partners", salons.keySet())
                .query((rs, i) -> salons.get(rs.getObject("partner_id", UUID.class)).masters.add(rs.getObject("id", UUID.class)))
                .list();
    }

    private void visits(Map<UUID, Salon> salons, Instant from, Instant to, UUID excludeAppointmentId) {
        jdbc.sql("""
                        SELECT partner_id, specialist_id, slot_start, slot_end FROM appointment_request
                        WHERE partner_id IN (:partners)
                          AND status IN ('pending','confirmed','assigned','accepted','in_progress')
                          AND (CAST(:exclude AS uuid) IS NULL OR id <> :exclude)
                          AND slot_start < :to AND :from < slot_end
                        """)
                .param("partners", salons.keySet())
                .param("exclude", excludeAppointmentId)
                .param("from", from.atOffset(ZoneOffset.UTC))
                .param("to", to.atOffset(ZoneOffset.UTC))
                .query((rs, i) -> {
                    Salon salon = salons.get(rs.getObject("partner_id", UUID.class));
                    UUID master = rs.getObject("specialist_id", UUID.class);
                    Interval interval = interval(rs, "slot_start", "slot_end");
                    if (master == null) return salon.unassigned.add(interval);
                    return salon.busy.computeIfAbsent(master, id -> new ArrayList<>()).add(interval);
                })
                .list();
    }

    private void timeOff(Map<UUID, Salon> salons, Instant from, Instant to) {
        jdbc.sql("""
                        SELECT partner_id, specialist_id, starts_at, ends_at FROM specialist_time_off
                        WHERE partner_id IN (:partners) AND starts_at < :to AND :from < ends_at
                        """)
                .param("partners", salons.keySet())
                .param("from", from.atOffset(ZoneOffset.UTC))
                .param("to", to.atOffset(ZoneOffset.UTC))
                .query((rs, i) -> salons.get(rs.getObject("partner_id", UUID.class)).busy
                        .computeIfAbsent(rs.getObject("specialist_id", UUID.class), id -> new ArrayList<>())
                        .add(interval(rs, "starts_at", "ends_at")))
                .list();
    }

    /** Time outside a specialist's own hours occupies them like any block. */
    private void offHours(Map<UUID, Salon> salons, Instant from, Instant to) {
        for (var week : schedules.weeks(salons.keySet())) {
            var off = week.hours().offTimes(week.zone(), from.atZone(week.zone()).toLocalDate(),
                    to.atZone(week.zone()).toLocalDate());
            salons.get(week.partnerId()).busy.computeIfAbsent(week.specialistId(), id -> new ArrayList<>()).addAll(off);
        }
    }

    private static Interval interval(ResultSet rs, String start, String end) throws SQLException {
        return new Interval(rs.getObject(start, OffsetDateTime.class).toInstant(), rs.getObject(end, OffsetDateTime.class).toInstant());
    }
}
