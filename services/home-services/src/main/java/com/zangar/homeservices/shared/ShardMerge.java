package com.zangar.homeservices.shared;

import java.lang.reflect.RecordComponent;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Base64;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * One answer out of the answers of several shards. City rows are disjoint between shards (V102), so lists join and
 * counts add up. Options, separated by {@code ;}: {@code sort=field,field-} ({@code -} descending), {@code limit=n},
 * {@code first=field,field} (fields that describe shared data and must not be added), {@code group=field} (the count
 * of a bucket list: buckets equal in everything else are added).
 */
public final class ShardMerge {
    private final List<String> sort;
    private final int limit;
    private final Set<String> first;
    private final String group;

    private ShardMerge(List<String> sort, int limit, Set<String> first, String group) {
        this.sort = sort;
        this.limit = limit;
        this.first = first;
        this.group = group;
    }

    static Map<String, String> options(String text) {
        Map<String, String> options = new LinkedHashMap<>();
        for (String option : text.split(";")) {
            String[] pair = option.split("=", 2);
            if (pair.length == 2) {
                options.put(pair[0], pair[1]);
            }
        }
        return options;
    }

    static ShardMerge of(String text) {
        Map<String, String> options = options(text);
        return new ShardMerge(split(options.get("sort")),
                Integer.parseInt(options.getOrDefault("limit", String.valueOf(Integer.MAX_VALUE))),
                Set.copyOf(split(options.get("first"))), options.get("group"));
    }

    private static List<String> split(String text) {
        return text == null ? List.of() : Arrays.asList(text.split(","));
    }

    Object merge(List<?> parts) {
        List<?> present = parts.stream().filter(Objects::nonNull).toList();
        if (present.isEmpty()) {
            return null;
        }
        Object head = present.getFirst();
        if (head instanceof List<?>) {
            return list(present);
        }
        if (head instanceof Long) {
            return present.stream().mapToLong(p -> (Long) p).sum();
        }
        if (head instanceof Integer) {
            return present.stream().mapToInt(p -> (Integer) p).sum();
        }
        if (head instanceof Boolean) {
            return present.stream().anyMatch(Boolean.TRUE::equals);
        }
        return head instanceof Record ? record(head.getClass(), present) : head;
    }

    private List<?> list(List<?> parts) {
        List<Object> all = new ArrayList<>(parts.stream().flatMap(p -> ((List<?>) p).stream()).toList());
        if (all.isEmpty()) {
            return all;
        }
        boolean rows = all.getFirst() instanceof Record;
        if (rows && group != null && component(all.getFirst().getClass(), group) != null) {
            all = grouped(all);
        }
        Comparator<Object> order = null;
        for (String key : sort) {
            String name = key.endsWith("-") ? key.substring(0, key.length() - 1) : key;
            if (!rows || component(all.getFirst().getClass(), name) == null) {
                continue;
            }
            Comparator<Object> next = Comparator.comparing(item -> comparable(value(item, name)),
                    Comparator.nullsLast(Comparator.naturalOrder()));
            next = key.endsWith("-") ? next.reversed() : next;
            order = order == null ? next : order.thenComparing(next);
        }
        if (order != null) {
            all.sort(order);
        }
        return all.size() > limit ? List.copyOf(all.subList(0, limit)) : all;
    }

    private List<Object> grouped(List<Object> buckets) {
        Map<List<Object>, List<Object>> groups = new LinkedHashMap<>();
        for (Object bucket : buckets) {
            groups.computeIfAbsent(Arrays.stream(bucket.getClass().getRecordComponents())
                    .filter(c -> !c.getName().equals(group)).map(c -> value(bucket, c.getName())).toList(),
                    key -> new ArrayList<>()).add(bucket);
        }
        return groups.values().stream()
                .map(same -> record(same.getFirst().getClass(), same, Set.of(group)))
                .collect(Collectors.toCollection(ArrayList::new));
    }

    private Object record(Class<?> type, List<?> parts) {
        return record(type, parts, null);
    }

    /** Component by component; with {@code only}, every other component is taken from the first part. */
    private Object record(Class<?> type, List<?> parts, Set<String> only) {
        RecordComponent[] components = type.getRecordComponents();
        Object[] values = new Object[components.length];
        for (int i = 0; i < components.length; i++) {
            String name = components[i].getName();
            List<Object> each = parts.stream().map(p -> value(p, name)).toList();
            boolean keep = first.contains(name) || only != null && !only.contains(name);
            values[i] = keep ? each.getFirst() : merge(each);
        }
        return construct(type, values);
    }

    static Object construct(Class<?> type, Object[] values) {
        try {
            var constructor = type.getDeclaredConstructor(Arrays.stream(type.getRecordComponents())
                    .map(RecordComponent::getType).toArray(Class<?>[]::new));
            constructor.setAccessible(true);
            return constructor.newInstance(values);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException("cannot merge " + type.getSimpleName(), e);
        }
    }

    private static RecordComponent component(Class<?> type, String name) {
        return Arrays.stream(type.getRecordComponents()).filter(c -> c.getName().equals(name)).findFirst()
                .orElse(null);
    }

    static Object value(Object record, String name) {
        try {
            var accessor = component(record.getClass(), name).getAccessor();
            accessor.setAccessible(true);
            return accessor.invoke(record);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException("cannot read " + name, e);
        }
    }

    @SuppressWarnings("unchecked")
    private static Comparable<Object> comparable(Object value) {
        return (Comparable<Object>) (value instanceof java.util.UUID id ? id.toString() : value);
    }

    /** The keyset cursor of the client order list: the same one works on every shard. */
    static String cursor(Object lastRow) {
        return Base64.getUrlEncoder().withoutPadding().encodeToString(
                (value(lastRow, "createdAt") + "|" + value(lastRow, "id")).getBytes(StandardCharsets.UTF_8));
    }
}
