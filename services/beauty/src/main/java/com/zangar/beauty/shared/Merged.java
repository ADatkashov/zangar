package com.zangar.beauty.shared;

import com.zangar.beauty.web.PageQuery;
import com.zangar.beauty.web.PageResult;
import java.sql.PreparedStatement;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.List;
import java.util.function.Function;
import java.util.function.UnaryOperator;
import org.springframework.jdbc.core.JdbcTemplate;

/** One list out of the lists of several shards. With one database the single query is used unchanged. */
public final class Merged {
    private static final int CHUNK = 100;

    private Merged() { }

    /** A limited list: every shard returns its own first rows, the merged list keeps the first {@code limit}. */
    public static <T> List<T> list(Shards shards, int limit, Comparator<T> order, java.util.function.Supplier<List<T>> read) {
        if (!shards.several()) {
            return read.get();
        }
        return shards.each(read).stream().flatMap(Collection::stream).sorted(order).limit(limit).toList();
    }

    /** A page: the requested page lies within the first {@code offset + size} rows of every shard. */
    public static <T> PageResult<T> page(Shards shards, PageQuery page, UnaryOperator<List<T>> order,
                                         Function<PageQuery, PageResult<T>> read) {
        if (!shards.several()) {
            return read.apply(page);
        }
        long needed = page.offset() + page.size();
        List<PageResult<T>> parts = shards.each(() -> {
            List<T> items = new ArrayList<>();
            PageResult<T> part;
            int number = 0;
            do {
                part = read.apply(new PageQuery(number++, CHUNK));
                items.addAll(part.items());
            } while (part.hasNext() && items.size() < needed);
            return new PageResult<>(part.total(), items, part.hasNext());
        });
        List<T> all = order.apply(parts.stream().flatMap(p -> p.items().stream()).toList());
        return page.result(parts.stream().mapToLong(PageResult::total).sum(),
                all.stream().skip(page.offset()).limit(page.size()).toList());
    }

    public static <T> UnaryOperator<List<T>> by(Comparator<T> order) {
        return items -> items.stream().sorted(order).toList();
    }

    /** By a text column and then a tie-breaker, in the collation of the database that sorted each part. */
    public static <T> UnaryOperator<List<T>> byText(Shards shards, Function<T, String> text, Function<T, String> tie) {
        return items -> {
            List<T> tied = items.stream().sorted(Comparator.comparing(tie)).toList();
            String[] values = tied.stream().map(text).toArray(String[]::new);
            return new JdbcTemplate(shards.side(shards.primary())).query(connection -> {
                PreparedStatement statement = connection.prepareStatement(
                        "SELECT i FROM unnest(?) WITH ORDINALITY t(value, i) ORDER BY value, i");
                statement.setArray(1, connection.createArrayOf("text", values));
                return statement;
            }, (rs, i) -> tied.get(rs.getInt(1) - 1));
        };
    }
}
