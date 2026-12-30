package com.zangar.homeservices.shared;

import com.zangar.dbrouting.RoutingException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import java.util.concurrent.ConcurrentHashMap;
import javax.sql.DataSource;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Runs a report on the primary shard over the rows of every shard: counts, distinct people, averages and pages are
 * those of one database. The tables the report reads are found while it runs: their rows are gathered into temporary
 * tables of the transaction (V103) and the report is repeated until it touched no table that was not gathered. A shard
 * that cannot answer, or more rows than the limit, fails the report.
 */
@Component
class ShardUnion {
    private static final int BATCH = 500;
    private static final int ATTEMPTS = 8;
    private static final String SCANS = """
            SELECT coalesce(root.relname, s.relname) AS name,
                   sum(coalesce(s.seq_scan, 0) + coalesce(s.idx_scan, 0)) AS scans
            FROM pg_stat_xact_user_tables s
            LEFT JOIN pg_class root ON root.oid = pg_partition_root(s.relid)
            WHERE s.schemaname = 'public' GROUP BY 1""";

    /** The work of one attempt; repeatable, because a repeated attempt rolls the earlier one back. */
    interface Report {
        Object run() throws Throwable;
    }

    private static final class Thrown extends RuntimeException {
        private Thrown(Throwable cause) {
            super(cause);
        }
    }

    private record Attempt(Object result, Set<String> missing) { }

    private final Shards shards;
    private final ObjectProvider<DataSource> dataSource;
    private final ObjectProvider<PlatformTransactionManager> transactions;
    private final long maxRows;
    private final Map<String, Set<String>> known = new ConcurrentHashMap<>();

    ShardUnion(Shards shards, ObjectProvider<DataSource> dataSource,
               ObjectProvider<PlatformTransactionManager> transactions,
               @Value("${zangar.routing.report-max-rows:200000}") long maxRows) {
        this.shards = shards;
        this.dataSource = dataSource;
        this.transactions = transactions;
        this.maxRows = maxRows;
    }

    Object run(String report, Report work) throws Throwable {
        Set<String> tables = new TreeSet<>(known.getOrDefault(report, Set.of()));
        TransactionTemplate transaction = new TransactionTemplate(transactions.getObject());
        transaction.setIsolationLevel(TransactionDefinition.ISOLATION_REPEATABLE_READ);
        for (int attempt = 0; attempt < ATTEMPTS; attempt++) {
            Attempt outcome;
            try {
                outcome = transaction.execute(status -> {
                    Attempt done = attempt(tables, work);
                    if (!done.missing().isEmpty()) {
                        status.setRollbackOnly();
                    }
                    return done;
                });
            } catch (Thrown thrown) {
                throw thrown.getCause();
            }
            if (outcome.missing().isEmpty()) {
                known.put(report, Set.copyOf(tables));
                return outcome.result();
            }
            tables.addAll(outcome.missing());
        }
        throw new RoutingException("report " + report + " did not settle on its tables");
    }

    private Attempt attempt(Set<String> tables, Report work) {
        JdbcClient jdbc = JdbcClient.create(dataSource.getObject());
        Set<String> gatherable = Set.copyOf(jdbc.sql("SELECT table_name FROM home_union_tables()")
                .query(String.class).list());
        if (!tables.isEmpty()) {
            gather(jdbc, tables);
        }
        Map<String, Long> before = scans(jdbc);
        Object result;
        try {
            result = work.run();
        } catch (Throwable failure) {
            Set<String> missing = missing(jdbc, before, tables, gatherable, failure);
            if (missing.isEmpty()) {
                throw new Thrown(failure);
            }
            return new Attempt(null, missing);
        }
        return new Attempt(result, missing(jdbc, before, tables, gatherable, null));
    }

    /** The tables the attempt read from the primary alone. A failed transaction can no longer be asked. */
    private Set<String> missing(JdbcClient jdbc, Map<String, Long> before, Set<String> tables, Set<String> gatherable,
                                Throwable failure) {
        Map<String, Long> after;
        try {
            after = scans(jdbc);
        } catch (RuntimeException unavailable) {
            if (failure != null) {
                throw new Thrown(failure);
            }
            throw unavailable;
        }
        Set<String> missing = new TreeSet<>();
        after.forEach((table, count) -> {
            if (count > before.getOrDefault(table, 0L) && gatherable.contains(table)) {
                if (tables.contains(table)) {
                    // Something read the real table although its gathered copy shadows it: the answer is not whole.
                    throw new RoutingException("a report bypassed the gathered rows of " + table);
                }
                missing.add(table);
            }
        });
        return missing;
    }

    private static Map<String, Long> scans(JdbcClient jdbc) {
        Map<String, Long> scans = new HashMap<>();
        jdbc.sql(SCANS).query(row -> {
            scans.put(row.getString("name"), row.getLong("scans"));
        });
        return scans;
    }

    private void gather(JdbcClient jdbc, Set<String> tables) {
        String names = String.join(",", tables);
        jdbc.sql("SELECT home_union_begin(string_to_array(:t, ','))").param("t", names).query().listOfRows();
        long rows = 0;
        for (String table : tables) {
            // Names come from home_union_tables(); home_union_begin refused anything else.
            rows += jdbc.sql("INSERT INTO pg_temp." + table + " SELECT * FROM public." + table).update();
        }
        for (String code : shards.codes()) {
            if (!code.equals(shards.primary())) {
                JdbcTemplate other = new JdbcTemplate(shards.router().sideDataSource(code));
                other.setFetchSize(BATCH);
                for (String table : tables) {
                    rows += copy(jdbc, other, table, maxRows - rows);
                }
            }
        }
        if (rows > maxRows) {
            throw new RoutingException("a report over several shards is limited to " + maxRows + " rows");
        }
        jdbc.sql("SELECT home_union_seal(string_to_array(:t, ','))").param("t", names).query().listOfRows();
        jdbc.sql("SET LOCAL search_path = pg_temp, public").update();
    }

    private long copy(JdbcClient jdbc, JdbcTemplate from, String table, long room) {
        String insert = "INSERT INTO pg_temp." + table + " SELECT * FROM jsonb_populate_recordset(NULL::pg_temp."
                + table + ", CAST(:rows AS jsonb)) ON CONFLICT DO NOTHING";
        List<String> batch = new ArrayList<>(BATCH);
        long[] read = {0};
        from.query("SELECT to_jsonb(t)::text FROM " + table + " t", row -> {
            batch.add(row.getString(1));
            if (++read[0] > room) {
                throw new RoutingException("a report over several shards is limited to " + maxRows + " rows");
            }
            if (batch.size() == BATCH) {
                jdbc.sql(insert).param("rows", "[" + String.join(",", batch) + "]").update();
                batch.clear();
            }
        });
        if (!batch.isEmpty()) {
            jdbc.sql(insert).param("rows", "[" + String.join(",", batch) + "]").update();
        }
        return read[0];
    }
}
