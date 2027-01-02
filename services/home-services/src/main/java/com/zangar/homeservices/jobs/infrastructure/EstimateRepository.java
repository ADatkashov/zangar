package com.zangar.homeservices.jobs.infrastructure;

import com.zangar.homeservices.booking.domain.OpenEstimates;
import com.zangar.homeservices.booking.domain.OperatorPrice;
import com.zangar.homeservices.shared.OrderAmount;
import com.zangar.homeservices.jobs.application.JobDtos.*;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import tools.jackson.databind.ObjectMapper;
import static com.zangar.homeservices.shared.WireTime.iso;

@Repository
public class EstimateRepository implements OpenEstimates, OperatorPrice {
    private final JdbcClient jdbc;

    private final ObjectMapper json;

    public EstimateRepository(JdbcClient jdbc, ObjectMapper json) {
        this.jdbc = jdbc;
        this.json = json;
    }

    private List<EstimateRevisionView> history(String stored) {
        return List.of(json.readValue(stored, EstimateRevisionView[].class)).stream()
                .map(r -> new EstimateRevisionView(r.revision(), r.title(), r.amountTenge(), r.note(), r.lines(),
                        iso(OffsetDateTime.parse(r.replacedAt())))).toList();
    }

    @Override
    public Integer agreed(UUID booking) {
        return (Integer) jdbc.sql("SELECT CASE WHEN b.price_type = 'fixed' OR EXISTS (SELECT 1 FROM estimate e WHERE e.booking_id = b.id"
                        + " AND e.kind = 'estimate' AND e.status = 'approved') THEN " + OrderAmount.SQL + "::int END FROM booking_request b WHERE b.id = :b")
                .param("b", booking).query((rs, n) -> rs.getObject(1)).list().getFirst();
    }

    @Override
    public void set(UUID booking, int amountTenge) {
        jdbc.sql("""
                UPDATE estimate SET status = 'withdrawn', decided_at = current_timestamp
                WHERE booking_id = :b AND status IN ('proposed','approved')""").param("b", booking).update();
        jdbc.sql("""
                INSERT INTO estimate(id, booking_id, kind, title, amount_tenge, status, decided_at)
                VALUES (:id, :b, 'estimate', 'Решение оператора', :a, 'approved', current_timestamp)""")
                .param("id", UUID.randomUUID()).param("b", booking).param("a", amountTenge).update();
    }

    @Override
    public void withdrawOpen(UUID booking) {
        jdbc.sql("UPDATE estimate SET status = 'withdrawn', decided_at = current_timestamp WHERE booking_id = :b AND status = 'proposed'")
                .param("b", booking).update();
    }

    /** Throws DuplicateKeyException when the booking already has an open estimate. */
    public void insertEstimate(UUID id, UUID booking, String kind, String title, int amount, String note, UUID specialist) {
        jdbc.sql("""
                INSERT INTO estimate(id, booking_id, kind, title, amount_tenge, note, proposed_by)
                VALUES (:id, :b, :k, :t, :a, :n, :s)""")
                .param("id", id).param("b", booking).param("k", kind).param("t", title).param("a", amount).param("n", note)
                .param("s", specialist).update();
    }

    @Override
    public boolean awaitsEstimate(UUID booking) {
        return jdbc.sql("""
                SELECT EXISTS (SELECT 1 FROM booking_request b WHERE b.id = :b AND b.price_type IS DISTINCT FROM 'fixed'
                  AND NOT EXISTS (SELECT 1 FROM estimate e WHERE e.booking_id = b.id AND e.kind = 'estimate' AND e.status = 'approved'))""")
                .param("b", booking).query(Boolean.class).single();
    }

    @Override
    public boolean hasOpenEstimate(UUID booking) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM estimate WHERE booking_id = :b AND status = 'proposed')")
                .param("b", booking).query(Boolean.class).single();
    }

    public List<EstimateView> estimates(UUID booking) {
        var rows = jdbc.sql("""
                SELECT id, booking_id, kind, title, amount_tenge, note, status, created_at, decided_at, revision, revised_at, previous_revisions
                FROM estimate WHERE booking_id = :b ORDER BY created_at, id""")
                .param("b", booking).query((rs, n) -> new EstimateView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getInt(5), rs.getString(6), rs.getString(7),
                        iso(rs.getObject(8, OffsetDateTime.class)),
                        rs.getObject(9, OffsetDateTime.class) == null ? null : iso(rs.getObject(9, OffsetDateTime.class)), List.of(), rs.getInt(10),
                        rs.getObject(11, OffsetDateTime.class) == null ? null : iso(rs.getObject(11, OffsetDateTime.class)), history(rs.getString(12)))).list();
        if (rows.isEmpty()) return rows;
        var lines = jdbc.sql("""
                SELECT id, estimate_id, kind, title, qty, unit, unit_price_tenge, line_total_tenge, position
                FROM estimate_line WHERE estimate_id IN (:ids) ORDER BY estimate_id, position""")
                .param("ids", rows.stream().map(EstimateView::id).toList())
                .query((rs, n) -> java.util.Map.entry(rs.getObject(2, UUID.class), new EstimateLineView(rs.getObject(1, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getInt(5), rs.getString(6), rs.getInt(7), rs.getInt(8), rs.getInt(9)))).list();
        java.util.Map<UUID, List<EstimateLineView>> byEstimate = new java.util.LinkedHashMap<>();
        for (var e : lines) byEstimate.computeIfAbsent(e.getKey(), k -> new java.util.ArrayList<>()).add(e.getValue());
        return rows.stream().map(e -> new EstimateView(e.id(), e.bookingId(), e.kind(), e.title(), e.amountTenge(), e.note(), e.status(),
                e.createdAt(), e.decidedAt(), byEstimate.getOrDefault(e.id(), List.of()), e.revision(), e.revisedAt(),
                e.previousRevisions())).toList();
    }

    /** Inserts the priced positions of a freshly proposed estimate, in request order. */
    public void insertEstimateLines(UUID estimateId, List<EstimateLineInput> lines) {
        int position = 1;
        for (var l : lines) {
            String unit = l.unit() == null || l.unit().strip().isEmpty() ? "шт" : l.unit().strip();
            jdbc.sql("""
                    INSERT INTO estimate_line(id, estimate_id, position, kind, title, qty, unit, unit_price_tenge, line_total_tenge)
                    VALUES (:id, :e, :p, :k, :t, :q, :u, :price, :total)""")
                    .param("id", UUID.randomUUID()).param("e", estimateId).param("p", position++)
                    .param("k", l.kind()).param("t", l.title().strip()).param("q", l.qty()).param("u", unit)
                    .param("price", l.unitPriceTenge()).param("total", l.qty() * l.unitPriceTenge()).update();
        }
    }

    public boolean estimateOpen(UUID booking, UUID estimate) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM estimate WHERE id = :e AND booking_id = :b)").param("e", estimate).param("b", booking)
                .query(Boolean.class).single();
    }

    /** Consumer decision: only the owner of the booking, only while proposed. Without a revision, only a price never revised. */
    public boolean decideEstimate(String consumer, UUID booking, UUID estimate, String to, Integer expectedRevision) {
        return jdbc.sql("""
                UPDATE estimate SET status = :to, decided_at = current_timestamp
                WHERE id = :e AND booking_id = :b AND status = 'proposed' AND revision = COALESCE(CAST(:rev AS integer), 1)
                  AND EXISTS (SELECT 1 FROM booking_request r WHERE r.id = :b AND r.consumer_subject = :c)""")
                .param("to", to).param("e", estimate).param("b", booking).param("c", consumer).param("rev", expectedRevision).update() == 1;
    }

    /** Only the proposing specialist can withdraw, only while proposed. */
    public boolean withdrawEstimate(UUID specialist, UUID booking, UUID estimate) {
        return jdbc.sql("""
                UPDATE estimate SET status = 'withdrawn', decided_at = current_timestamp
                WHERE id = :e AND booking_id = :b AND status = 'proposed' AND proposed_by = :s""")
                .param("e", estimate).param("b", booking).param("s", specialist).update() == 1;
    }

    /** Revision of an open estimate: only while proposed; the revision counter makes the new version distinguishable for the consumer. */
    public boolean reviseEstimate(UUID booking, UUID estimate, String title, int amount, String note) {
        return jdbc.sql("""
                UPDATE estimate SET title = :t, amount_tenge = :a, note = :n, revision = revision + 1, revised_at = current_timestamp,
                  previous_revisions = previous_revisions || jsonb_build_array(jsonb_build_object(
                    'revision', revision, 'title', title, 'amountTenge', amount_tenge, 'note', note, 'replacedAt', current_timestamp,
                    'lines', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', l.id, 'kind', l.kind, 'title', l.title, 'qty', l.qty,
                        'unit', l.unit, 'unitPriceTenge', l.unit_price_tenge, 'lineTotalTenge', l.line_total_tenge, 'position', l.position)
                        ORDER BY l.position) FROM estimate_line l WHERE l.estimate_id = estimate.id), '[]'::jsonb)))
                WHERE id = :e AND booking_id = :b AND status = 'proposed'""")
                .param("t", title).param("a", amount).param("n", note).param("e", estimate).param("b", booking).update() == 1;
    }

    /** The lines of an open estimate are replaced as a whole (same transaction as the revision). */
    public void replaceEstimateLines(UUID estimate, List<EstimateLineInput> lines) {
        jdbc.sql("DELETE FROM estimate_line WHERE estimate_id = :e").param("e", estimate).update();
        if (!lines.isEmpty()) insertEstimateLines(estimate, lines);
    }

    /** Current revision of an open estimate, or empty when it is missing or no longer open. */
    public java.util.Optional<Integer> openRevision(UUID booking, UUID estimate) {
        return jdbc.sql("SELECT revision FROM estimate WHERE id = :e AND booking_id = :b AND status = 'proposed'")
                .param("e", estimate).param("b", booking).query(Integer.class).optional();
    }
}
