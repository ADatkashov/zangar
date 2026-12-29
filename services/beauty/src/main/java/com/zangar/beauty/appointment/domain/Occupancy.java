package com.zangar.beauty.appointment.domain;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * What already occupies one salon: its bookable masters, their fixed time (own visits and time off) and the
 * visits booked as "any master". A new visit is accepted only if every "any master" visit it touches can
 * still get one master for its whole duration.
 */
public record Occupancy(List<UUID> masters, Map<UUID, List<Interval>> busy, List<Interval> unassigned) {
    /** Search bound; a salon that needs more steps than this is treated as full. */
    private static final int SEARCH_LIMIT = 20_000;

    public boolean canTake(Interval visit, UUID specialistId) {
        List<Interval> open = touching(visit);
        List<List<Interval>> taken = new ArrayList<>();
        for (UUID master : masters) {
            List<Interval> own = new ArrayList<>(busy.getOrDefault(master, List.of()));
            if (master.equals(specialistId)) {
                if (own.stream().anyMatch(visit::overlaps)) return false;
                own.add(visit);
            }
            taken.add(own);
        }
        if (specialistId == null) {
            open.add(visit);
        } else if (!masters.contains(specialistId)) {
            return false;
        }
        open.sort(Comparator.comparing(Interval::start).thenComparing(Interval::end));
        return place(open, 0, taken, new int[] {SEARCH_LIMIT});
    }

    /**
     * Whether a master can be taken out for this time: every "any master" visit it touches must still get another
     * master. The master's own visits are not judged here.
     */
    public boolean canBlock(Interval block, UUID specialistId) {
        List<Interval> open = touching(block);
        if (open.isEmpty() || !masters.contains(specialistId)) return true;
        List<List<Interval>> taken = new ArrayList<>();
        for (UUID master : masters) {
            List<Interval> own = new ArrayList<>(busy.getOrDefault(master, List.of()));
            if (master.equals(specialistId)) own.add(block);
            taken.add(own);
        }
        open.sort(Comparator.comparing(Interval::start).thenComparing(Interval::end));
        return place(open, 0, taken, new int[] {SEARCH_LIMIT});
    }

    /** Whether the already booked "any master" visit at this time can still get a master. */
    public boolean stillPlaceable(Interval booked) {
        List<Interval> open = touching(booked);
        List<List<Interval>> taken = new ArrayList<>();
        for (UUID master : masters) {
            taken.add(new ArrayList<>(busy.getOrDefault(master, List.of())));
        }
        open.sort(Comparator.comparing(Interval::start).thenComparing(Interval::end));
        return place(open, 0, taken, new int[] {SEARCH_LIMIT});
    }

    /** The "any master" visits connected to the new one by a chain of overlaps; others are unaffected. */
    private List<Interval> touching(Interval visit) {
        List<Interval> rest = new ArrayList<>(unassigned);
        List<Interval> connected = new ArrayList<>();
        List<Interval> frontier = new ArrayList<>(List.of(visit));
        while (!frontier.isEmpty()) {
            Interval current = frontier.removeLast();
            for (var candidates = rest.iterator(); candidates.hasNext(); ) {
                Interval candidate = candidates.next();
                if (candidate.overlaps(current)) {
                    candidates.remove();
                    connected.add(candidate);
                    frontier.add(candidate);
                }
            }
        }
        return connected;
    }

    private boolean place(List<Interval> open, int index, List<List<Interval>> taken, int[] budget) {
        if (index == open.size()) return true;
        Interval next = open.get(index);
        for (List<Interval> own : taken) {
            if (--budget[0] < 0) return false;
            if (own.stream().anyMatch(next::overlaps)) continue;
            own.add(next);
            boolean placed = place(open, index + 1, taken, budget);
            own.removeLast();
            if (placed) return true;
        }
        return false;
    }
}
