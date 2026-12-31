package com.zangar.beauty.appointment.domain;

import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * What already occupies one salon: its bookable masters, their fixed time (own visits and time off) and the
 * visits booked as "any master". A new visit is accepted only if every "any master" visit it touches can
 * still get one master who performs its services for its whole duration.
 *
 * <p>{@code performers} lists, per service, the only masters who perform it; a service without an entry is open to all.
 */
public record Occupancy(List<UUID> masters, Map<UUID, List<Interval>> busy, List<Demand> unassigned,
                        Map<UUID, Set<UUID>> performers) {
    /** A booked "any master" visit and the services one master has to perform in it. */
    public record Demand(Interval time, List<UUID> services) {}

    /** Search bound; a salon that needs more steps than this is treated as full. */
    private static final int SEARCH_LIMIT = 20_000;

    /** Whether the master performs every one of the services. */
    public boolean performs(UUID specialistId, Collection<UUID> services) {
        return services.stream().allMatch(service -> {
            Set<UUID> only = performers.get(service);
            return only == null || only.contains(specialistId);
        });
    }

    public boolean canTake(Interval visit, UUID specialistId) {
        return canTake(visit, specialistId, List.of());
    }

    public boolean canTake(Interval visit, UUID specialistId, List<UUID> services) {
        List<Demand> open = touching(visit);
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
            open.add(new Demand(visit, services));
        } else if (!masters.contains(specialistId) || !performs(specialistId, services)) {
            return false;
        }
        sort(open);
        return place(open, 0, taken, new int[] {SEARCH_LIMIT});
    }

    /**
     * Whether a master can be taken out for this time: every "any master" visit it touches must still get another
     * master. The master's own visits are not judged here.
     */
    public boolean canBlock(Interval block, UUID specialistId) {
        List<Demand> open = touching(block);
        if (open.isEmpty() || !masters.contains(specialistId)) return true;
        List<List<Interval>> taken = new ArrayList<>();
        for (UUID master : masters) {
            List<Interval> own = new ArrayList<>(busy.getOrDefault(master, List.of()));
            if (master.equals(specialistId)) own.add(block);
            taken.add(own);
        }
        sort(open);
        return place(open, 0, taken, new int[] {SEARCH_LIMIT});
    }

    /** Whether the already booked "any master" visit at this time can still get a master. */
    public boolean stillPlaceable(Interval booked) {
        List<Demand> open = touching(booked);
        List<List<Interval>> taken = new ArrayList<>();
        for (UUID master : masters) {
            taken.add(new ArrayList<>(busy.getOrDefault(master, List.of())));
        }
        sort(open);
        return place(open, 0, taken, new int[] {SEARCH_LIMIT});
    }

    private static void sort(List<Demand> demands) {
        demands.sort(Comparator.comparing((Demand d) -> d.time().start()).thenComparing(d -> d.time().end()));
    }

    /** The "any master" visits connected to the new one by a chain of overlaps; others are unaffected. */
    private List<Demand> touching(Interval visit) {
        List<Demand> rest = new ArrayList<>(unassigned);
        List<Demand> connected = new ArrayList<>();
        List<Interval> frontier = new ArrayList<>(List.of(visit));
        while (!frontier.isEmpty()) {
            Interval current = frontier.removeLast();
            for (var candidates = rest.iterator(); candidates.hasNext(); ) {
                Demand candidate = candidates.next();
                if (candidate.time().overlaps(current)) {
                    candidates.remove();
                    connected.add(candidate);
                    frontier.add(candidate.time());
                }
            }
        }
        return connected;
    }

    private boolean place(List<Demand> open, int index, List<List<Interval>> taken, int[] budget) {
        if (index == open.size()) return true;
        Demand next = open.get(index);
        for (int master = 0; master < taken.size(); master++) {
            if (--budget[0] < 0) return false;
            List<Interval> own = taken.get(master);
            if (!performs(masters.get(master), next.services()) || own.stream().anyMatch(next.time()::overlaps)) continue;
            own.add(next.time());
            boolean placed = place(open, index + 1, taken, budget);
            own.removeLast();
            if (placed) return true;
        }
        return false;
    }
}
