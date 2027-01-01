package com.zangar.homeservices.specialists.infrastructure;

import com.zangar.homeservices.shared.WireTime;

import com.zangar.homeservices.specialists.application.SpecialistDtos.*;
import java.time.Instant;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Weekly hours of companies and their specialists, and the availability they imply. */
@Repository
public class ScheduleRepository {
    private final JdbcClient jdbc;

    public ScheduleRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public List<ScheduleDay> schedule(UUID partnerId) {
        return jdbc.sql("SELECT weekday, start_time, end_time FROM partner_schedule WHERE partner_id = :p ORDER BY weekday")
                .param("p", partnerId).query((rs, n) -> new ScheduleDay((int) rs.getShort(1), rs.getObject(2, LocalTime.class).toString().substring(0, 5),
                        rs.getObject(3, LocalTime.class).toString().substring(0, 5))).list();
    }

    public List<ScheduleDay> specialistSchedule(UUID specialistId) {
        return jdbc.sql("SELECT weekday, start_time, end_time FROM specialist_schedule WHERE specialist_id = :s ORDER BY weekday")
                .param("s", specialistId)
                .query((rs, n) -> new ScheduleDay((int) rs.getShort(1), rs.getObject(2, LocalTime.class).toString().substring(0, 5),
                        rs.getObject(3, LocalTime.class).toString().substring(0, 5))).list();
    }

    public void replaceSpecialistSchedule(UUID specialistId, List<ScheduleDay> days) {
        jdbc.sql("DELETE FROM specialist_schedule WHERE specialist_id = :s").param("s", specialistId).update();
        for (ScheduleDay d : days) {
            jdbc.sql("INSERT INTO specialist_schedule(specialist_id, weekday, start_time, end_time) VALUES (:s, :w, :st, :en)")
                    .param("s", specialistId).param("w", d.weekday().shortValue())
                    .param("st", LocalTime.parse(d.start())).param("en", LocalTime.parse(d.end())).update();
        }
    }

    /**
     * Whether [slotStart] (+[slotMinutes]) fits the specialist's own weekly hours in Almaty wall-clock time.
     * No schedule rows means no personal restriction. The slot must lie fully inside the weekday window.
     */
    public boolean specialistWithinSchedule(UUID specialistId, java.time.OffsetDateTime slotStart, int slotMinutes) {
        var local = slotStart.atZoneSameInstant(WireTime.ZONE);
        if (onTimeOff(specialistId, local.toLocalDate())) return false;
        int weekday = local.getDayOfWeek().getValue();
        java.time.LocalTime from = local.toLocalTime();
        java.time.LocalTime to = from.plusMinutes(slotMinutes);
        Boolean hasRows = jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist_schedule WHERE specialist_id = :s)")
                .param("s", specialistId).query(Boolean.class).single();
        if (!hasRows) return true;
        return jdbc.sql("""
                        SELECT EXISTS (SELECT 1 FROM specialist_schedule
                        WHERE specialist_id = :s AND weekday = :w AND start_time <= :from AND :to <= end_time)""")
                .param("s", specialistId).param("w", weekday).param("from", from).param("to", to).query(Boolean.class).single();
    }

    /**
     * Whether at least one specialist of the partner can actually take a job at [slotStart]:
     * active, on shift, personal weekly hours covering the whole slot (no rows = unrestricted),
     * and no overlapping live job already assigned to them. [excludeBooking] frees the rescheduling
     * booking's own specialist. This is availability, not a reservation: unassigned pending
     * requests deliberately do not block a specialist for other offers.
     */
    public boolean slotHasAvailableSpecialist(UUID partnerId, Instant slotStart, int slotMinutes, UUID excludeBooking) {
        var start = slotStart.atOffset(java.time.ZoneOffset.UTC);
        var end = slotStart.plusSeconds(slotMinutes * 60L).atOffset(java.time.ZoneOffset.UTC);
        return jdbc.sql("""
                        SELECT EXISTS (
                          SELECT 1 FROM specialist s
                          WHERE s.partner_id = :p AND s.active AND s.available AND NOT s.restricted
                          AND (NOT EXISTS (SELECT 1 FROM specialist_schedule ss0 WHERE ss0.specialist_id = s.id)
                               OR EXISTS (SELECT 1 FROM specialist_schedule ss
                                          WHERE ss.specialist_id = s.id
                                            AND ss.weekday = CAST(EXTRACT(ISODOW FROM (:start AT TIME ZONE 'Asia/Almaty')) AS smallint)
                                            AND ss.start_time <= CAST(:start AT TIME ZONE 'Asia/Almaty' AS time)
                                            AND CAST(:start AT TIME ZONE 'Asia/Almaty' AS time) + (:mins || ' minutes')::interval <= ss.end_time))
                          AND NOT EXISTS (SELECT 1 FROM specialist_time_off t WHERE t.specialist_id = s.id
                                          AND CAST(:start AT TIME ZONE 'Asia/Almaty' AS date) BETWEEN t.starts_on AND t.ends_on)
                          AND NOT EXISTS (SELECT 1 FROM booking_request b2
                                          WHERE b2.specialist_id = s.id AND b2.id <> :x
                                            AND b2.status IN ('assigned','accepted','en_route','arrived','in_progress')
                                            AND b2.slot_start < :end
                                            AND :start < b2.slot_start + (b2.slot_minutes || ' minutes')::interval))""")
                .param("p", partnerId).param("start", start).param("end", end).param("mins", slotMinutes)
                .param("x", excludeBooking == null ? new UUID(0, 0) : excludeBooking)
                .query(Boolean.class).single();
    }

    /** Serialises everything that gives one specialist a time, until the transaction ends. */
    public void lockSpecialist(UUID specialistId) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtextextended(:k, 0))").param("k", "specialist:" + specialistId).query(Object.class).optional();
    }

    /** Whether a live job of the specialist, other than {@code excludeBooking}, overlaps [slotStart, +slotMinutes). */
    public boolean specialistHasOverlap(UUID specialistId, Instant slotStart, int slotMinutes, UUID excludeBooking) {
        return jdbc.sql("""
                        SELECT EXISTS (SELECT 1 FROM booking_request
                          WHERE specialist_id = :s AND id <> :x
                            AND status IN ('assigned','accepted','en_route','arrived','in_progress')
                            AND slot_start < :end AND :start < slot_start + (slot_minutes || ' minutes')::interval)""")
                .param("s", specialistId).param("x", excludeBooking)
                .param("start", slotStart.atOffset(java.time.ZoneOffset.UTC))
                .param("end", slotStart.plusSeconds(slotMinutes * 60L).atOffset(java.time.ZoneOffset.UTC))
                .query(Boolean.class).single();
    }

    public boolean onTimeOff(UUID specialistId, java.time.LocalDate day) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist_time_off WHERE specialist_id = :s AND :d BETWEEN starts_on AND ends_on)")
                .param("s", specialistId).param("d", day).query(Boolean.class).single();
    }

    /** Current and future periods; past ones are history nobody acts on. */
    public List<TimeOff> timeOff(UUID specialistId, java.time.LocalDate today) {
        return jdbc.sql("""
                        SELECT id, starts_on, ends_on FROM specialist_time_off
                        WHERE specialist_id = :s AND ends_on >= :today ORDER BY starts_on, id""")
                .param("s", specialistId).param("today", today)
                .query((rs, n) -> new TimeOff(rs.getObject(1, UUID.class), rs.getObject(2, java.time.LocalDate.class),
                        rs.getObject(3, java.time.LocalDate.class))).list();
    }

    public void addTimeOff(UUID id, UUID specialistId, java.time.LocalDate from, java.time.LocalDate to) {
        jdbc.sql("INSERT INTO specialist_time_off(id, specialist_id, starts_on, ends_on) VALUES (:id, :s, :f, :t)")
                .param("id", id).param("s", specialistId).param("f", from).param("t", to).update();
    }

    public boolean removeTimeOff(UUID specialistId, UUID id) {
        return jdbc.sql("DELETE FROM specialist_time_off WHERE id = :id AND specialist_id = :s")
                .param("id", id).param("s", specialistId).update() == 1;
    }

    public void replaceSchedule(UUID partnerId, List<ScheduleDay> days) {
        jdbc.sql("DELETE FROM partner_schedule WHERE partner_id = :p").param("p", partnerId).update();
        for (ScheduleDay d : days) {
            jdbc.sql("INSERT INTO partner_schedule(partner_id, weekday, start_time, end_time) VALUES (:p, :w, :s, :e)")
                    .param("p", partnerId).param("w", d.weekday().shortValue()).param("s", LocalTime.parse(d.start())).param("e", LocalTime.parse(d.end())).update();
        }
    }
}
