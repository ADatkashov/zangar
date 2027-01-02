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
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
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
        private final List<Occupancy.Demand> unassigned = new ArrayList<>();
        private final Map<UUID, Set<UUID>> performers = new HashMap<>();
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
        performers(salons);
        Map<UUID, Occupancy> result = new HashMap<>();
        salons.forEach((id, salon) -> result.put(id, new Occupancy(salon.masters, salon.busy, salon.unassigned, salon.performers)));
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
                        SELECT a.partner_id, a.specialist_id, a.slot_start, a.slot_end, a.service_id,
                               ARRAY(SELECT i.service_id FROM appointment_item i WHERE i.appointment_id = a.id) AS items
                        FROM appointment_request a
                        WHERE partner_id IN (:partners)
                          AND status IN ('pending','confirmed','assigned','accepted','in_progress')
                          AND (CAST(:exclude AS uuid) IS NULL OR a.id <> :exclude)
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
                    if (master == null) {
                        UUID[] items = (UUID[]) rs.getArray("items").getArray();
                        return salon.unassigned.add(new Occupancy.Demand(interval,
                                items.length > 0 ? List.of(items) : List.of(rs.getObject("service_id", UUID.class))));
                    }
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

    public Set<UUID> performing(UUID partnerId, List<UUID> serviceIds) {
        Salon salon = new Salon();
        performers(Map.of(partnerId, salon));
        Set<UUID> only = null;
        for (UUID service : serviceIds) {
            Set<UUID> listed = salon.performers.get(service);
            if (listed == null) continue;
            if (only == null) only = new HashSet<>(listed);
            else only.retainAll(listed);
        }
        return only;
    }

    private void performers(Map<UUID, Salon> salons) {
        jdbc.sql("SELECT partner_id, service_id, specialist_id FROM specialist_service WHERE partner_id IN (:partners)")
                .param("partners", salons.keySet())
                .query((rs, i) -> salons.get(rs.getObject("partner_id", UUID.class)).performers
                        .computeIfAbsent(rs.getObject("service_id", UUID.class), id -> new HashSet<>())
                        .add(rs.getObject("specialist_id", UUID.class)))
                .list();
    }

    /** The services of a booked visit. */
    public List<UUID> servicesOf(UUID appointmentId) {
        List<UUID> items = jdbc.sql("SELECT service_id FROM appointment_item WHERE appointment_id = :id ORDER BY position")
                .param("id", appointmentId).query(UUID.class).list();
        return !items.isEmpty() ? items
                : jdbc.sql("SELECT service_id FROM appointment_request WHERE id = :id")
                        .param("id", appointmentId).query(UUID.class).list();
    }

    private static Interval interval(ResultSet rs, String start, String end) throws SQLException {
        return new Interval(rs.getObject(start, OffsetDateTime.class).toInstant(), rs.getObject(end, OffsetDateTime.class).toInstant());
    }
}
