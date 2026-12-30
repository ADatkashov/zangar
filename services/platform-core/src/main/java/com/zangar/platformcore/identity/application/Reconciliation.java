package com.zangar.platformcore.identity.application;

import static com.zangar.platformcore.identity.domain.Fields.require;

import com.zangar.globaldata.Json;
import com.zangar.platformcore.identity.domain.Choice;
import com.zangar.platformcore.identity.domain.IdentityRecord;
import com.zangar.platformcore.identity.domain.RecordKind;
import com.zangar.platformcore.identity.domain.RecordParser;
import com.zangar.platformcore.identity.infrastructure.ChoiceStore;
import com.zangar.platformcore.identity.infrastructure.ErasureStore;
import com.zangar.platformcore.identity.infrastructure.RecordStore;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import tools.jackson.databind.JsonNode;

/** Compares what a domain holds with what the platform holds for it. Read only; nothing sent is stored or logged. */
public class Reconciliation {
    public static final int MAX_PAGE = 500;

    public record Entry(String id, JsonNode payload) { }

    /**
     * One page of one kind. {@code entries} are sorted by id and follow {@code after}; {@code last} says there is
     * nothing behind them, so that the platform can also report what only it has.
     */
    public record RecordPage(RecordKind kind, String after, boolean last, List<Entry> entries) { }

    /** {@code erased}: the domain still holds a person the platform has erased, and has to purge them. */
    public record RecordDiff(List<String> missing, List<String> different, List<String> extra, List<String> erased) {
        public boolean matches() {
            return missing.isEmpty() && different.isEmpty() && extra.isEmpty() && erased.isEmpty();
        }
    }

    public record Held(Choice.Kind kind, String subject, String scope, String name, boolean allowed) { }

    /**
     * Positions in the request. {@code violations}: the domain allows what the platform forbids. {@code stricter}: the
     * other way round. {@code unknown}: the platform has no act for it. {@code erased}: the person is erased.
     */
    public record ChoiceDiff(List<Integer> violations, List<Integer> stricter, List<Integer> unknown,
            List<Integer> erased) { }

    private final RecordStore records;
    private final ChoiceStore choices;
    private final ErasureStore erasures;

    public Reconciliation(RecordStore records, ChoiceStore choices, ErasureStore erasures) {
        this.records = records;
        this.choices = choices;
        this.erasures = erasures;
    }

    public RecordDiff records(String source, RecordPage page) {
        require(page != null && page.kind() != null && page.entries() != null && page.entries().size() <= MAX_PAGE
                && (page.last() || !page.entries().isEmpty()));
        String after = page.after() == null ? "" : page.after();
        String upTo = page.last() ? null : page.entries().getLast().id();
        Map<String, JsonNode> held = new LinkedHashMap<>(records.range(source, page.kind(), after, upTo));
        RecordDiff diff = new RecordDiff(new ArrayList<>(), new ArrayList<>(), new ArrayList<>(), new ArrayList<>());
        for (Entry entry : page.entries()) {
            require(entry != null && entry.payload() != null);
            IdentityRecord record = RecordParser.parse(page.kind(), entry.id(), entry.payload(), Instant.now());
            JsonNode mine = held.remove(entry.id());
            if (erasures.erased(record.subject())) {
                diff.erased().add(entry.id());
            } else if (mine == null) {
                diff.missing().add(entry.id());
            } else if (!mine.equals(Json.parse(record.payload().toString()))) {
                diff.different().add(entry.id());
            }
        }
        diff.extra().addAll(held.keySet());
        return diff;
    }

    public ChoiceDiff choices(List<Held> held) {
        require(held != null && held.size() <= MAX_PAGE);
        ChoiceDiff diff = new ChoiceDiff(new ArrayList<>(), new ArrayList<>(), new ArrayList<>(), new ArrayList<>());
        Map<String, List<ChoiceStore.Effective>> cache = new java.util.HashMap<>();
        for (int i = 0; i < held.size(); i++) {
            Held mine = held.get(i);
            require(mine != null && mine.kind() != null);
            Choice.of(mine.kind(), mine.subject(), mine.scope(), mine.name(), mine.allowed());
            if (erasures.erased(mine.subject())) {
                diff.erased().add(i);
                continue;
            }
            var platform = cache.computeIfAbsent(mine.subject(), choices::effective).stream()
                    .filter(c -> c.kind() == mine.kind() && c.scope().equals(mine.scope())
                            && c.name().equals(mine.name())).findFirst();
            if (platform.isEmpty()) {
                diff.unknown().add(i);
            } else if (platform.get().allowed() != mine.allowed()) {
                (mine.allowed() ? diff.violations() : diff.stricter()).add(i);
            }
        }
        return diff;
    }
}
