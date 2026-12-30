package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.application.MarketModels.Competitor;
import com.zangar.homeservices.marketing.application.MarketModels.CompetitorInput;
import com.zangar.homeservices.marketing.application.MarketModels.Count;
import com.zangar.homeservices.marketing.application.MarketModels.Observation;
import com.zangar.homeservices.marketing.application.MarketModels.ObservationFilter;
import com.zangar.homeservices.marketing.application.MarketModels.ObservationInput;
import com.zangar.homeservices.web.ControlPage;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Types;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class MarketIntelRepository {
    /** The period date is the day the source was read, or the day the note was entered (UTC) when there is none. */
    private static final String PERIOD = "coalesce(o.retrieved_on, (o.created_at AT TIME ZONE 'UTC')::date)";
    private static final String FILTER = """
             FROM mkt_market_observation o LEFT JOIN mkt_competitor c ON c.id = o.competitor_id
            WHERE (:competitor::uuid IS NULL OR o.competitor_id = :competitor) AND (:category::text IS NULL OR o.category = :category)
              AND (:kind::text IS NULL OR o.kind = :kind) AND (:direction::text IS NULL OR o.direction = :direction)
              AND (:from::date IS NULL OR %1$s >= :from) AND (:to::date IS NULL OR %1$s <= :to)
              AND (:archived OR o.archived_at IS NULL)""".formatted(PERIOD);
    private static final String SELECT = "SELECT o.*, c.name AS competitor_name";
    private static final String ORDER = " ORDER BY " + PERIOD + " DESC, o.created_at DESC, o.id";

    private final JdbcClient jdbc;

    MarketIntelRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public List<Competitor> competitors() {
        return jdbc.sql("SELECT * FROM mkt_competitor ORDER BY lower(name)").query((rs, n) -> competitor(rs)).list();
    }

    public Optional<Competitor> competitor(UUID id) {
        return jdbc.sql("SELECT * FROM mkt_competitor WHERE id = :id").param("id", id).query((rs, n) -> competitor(rs)).optional();
    }

    public boolean competitorNameTaken(String name, UUID except) {
        return jdbc.sql("SELECT count(*) FROM mkt_competitor WHERE lower(name) = lower(:n) AND (:id::uuid IS NULL OR id <> :id)")
                .param("n", name).param("id", except, Types.OTHER).query(Long.class).single() > 0;
    }

    public UUID insertCompetitor(CompetitorInput in, String actor) {
        return bind(jdbc.sql("INSERT INTO mkt_competitor (name, direction, website_url, note, active, created_by) "
                + "VALUES (:name, :direction, :url, :note, :active, :actor) RETURNING id"), in)
                .param("actor", actor).query(UUID.class).single();
    }

    public void updateCompetitor(UUID id, CompetitorInput in) {
        bind(jdbc.sql("UPDATE mkt_competitor SET name = :name, direction = :direction, website_url = :url, note = :note, "
                + "active = :active, updated_at = current_timestamp WHERE id = :id"), in).param("id", id).update();
    }

    private static JdbcClient.StatementSpec bind(JdbcClient.StatementSpec sql, CompetitorInput in) {
        return sql.param("name", in.name()).param("direction", in.direction(), Types.VARCHAR)
                .param("url", in.websiteUrl(), Types.VARCHAR).param("note", in.note(), Types.VARCHAR).param("active", in.active());
    }

    public UUID insertObservation(ObservationInput in, String actor) {
        return bind(jdbc.sql("""
                INSERT INTO mkt_market_observation (competitor_id, category, kind, origin, direction, city, title, body, source_url,
                    retrieved_on, created_by, updated_by)
                VALUES (:competitor, :category, :kind, :origin, :direction, :city, :title, :body, :url, :retrieved, :actor, :actor)
                RETURNING id"""), in).param("actor", actor).query(UUID.class).single();
    }

    public void updateObservation(UUID id, ObservationInput in, String actor) {
        bind(jdbc.sql("""
                UPDATE mkt_market_observation SET competitor_id = :competitor, category = :category, kind = :kind, origin = :origin,
                    direction = :direction, city = :city, title = :title, body = :body, source_url = :url, retrieved_on = :retrieved,
                    updated_by = :actor, updated_at = current_timestamp WHERE id = :id"""), in)
                .param("actor", actor).param("id", id).update();
    }

    private static JdbcClient.StatementSpec bind(JdbcClient.StatementSpec sql, ObservationInput in) {
        return sql.param("competitor", in.competitorId(), Types.OTHER).param("category", in.category()).param("kind", in.kind())
                .param("origin", in.origin()).param("direction", in.direction(), Types.VARCHAR)
                .param("city", in.city(), Types.VARCHAR).param("title", in.title()).param("body", in.body())
                .param("url", in.sourceUrl(), Types.VARCHAR).param("retrieved", in.retrievedOn(), Types.DATE);
    }

    public void archive(UUID id, String actor) {
        jdbc.sql("UPDATE mkt_market_observation SET archived_at = current_timestamp, updated_by = :actor, "
                + "updated_at = current_timestamp WHERE id = :id AND archived_at IS NULL").param("actor", actor).param("id", id).update();
    }

    public Optional<Observation> observation(UUID id) {
        return jdbc.sql(SELECT + " FROM mkt_market_observation o LEFT JOIN mkt_competitor c ON c.id = o.competitor_id WHERE o.id = :id")
                .param("id", id).query((rs, n) -> observation(rs)).optional();
    }

    public ControlPage<Observation> page(ObservationFilter f, int limit, int offset) {
        long total = filtered("SELECT count(*)" + FILTER, f).query(Long.class).single();
        return new ControlPage<>(total, list(f, limit, offset));
    }

    public List<Observation> list(ObservationFilter f, int limit, int offset) {
        return filtered(SELECT + FILTER + ORDER + " LIMIT :limit OFFSET :offset", f).param("limit", limit).param("offset", offset)
                .query((rs, n) -> observation(rs)).list();
    }

    public List<Count> counts(ObservationFilter f) {
        return filtered("SELECT o.category, o.kind, count(*) AS n" + FILTER + " GROUP BY o.category, o.kind ORDER BY 1, 2", f)
                .query((rs, n) -> new Count(rs.getString("category"), rs.getString("kind"), rs.getLong("n"))).list();
    }

    private JdbcClient.StatementSpec filtered(String sql, ObservationFilter f) {
        return jdbc.sql(sql).param("competitor", f.competitorId(), Types.OTHER).param("category", f.category(), Types.VARCHAR)
                .param("kind", f.kind(), Types.VARCHAR).param("direction", f.direction(), Types.VARCHAR)
                .param("from", f.from(), Types.DATE).param("to", f.to(), Types.DATE).param("archived", f.includeArchived());
    }

    private static Competitor competitor(ResultSet rs) throws SQLException {
        return new Competitor(rs.getObject("id", UUID.class), rs.getString("name"), rs.getString("direction"),
                rs.getString("website_url"), rs.getString("note"), rs.getBoolean("active"),
                rs.getObject("updated_at", OffsetDateTime.class));
    }

    private static Observation observation(ResultSet rs) throws SQLException {
        return new Observation(rs.getObject("id", UUID.class), rs.getObject("competitor_id", UUID.class),
                rs.getString("competitor_name"), rs.getString("category"), rs.getString("kind"), rs.getString("origin"),
                rs.getString("direction"), rs.getString("city"), rs.getString("title"), rs.getString("body"),
                rs.getString("source_url"), rs.getObject("retrieved_on", LocalDate.class),
                rs.getObject("archived_at") != null, rs.getString("updated_by"),
                rs.getObject("created_at", OffsetDateTime.class), rs.getObject("updated_at", OffsetDateTime.class));
    }
}
