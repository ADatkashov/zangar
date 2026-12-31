package com.zangar.globaldata;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.globaldata.consumer.ProjectionHandler;
import com.zangar.globaldata.consumer.ProjectionSync;
import com.zangar.globaldata.hub.StateStreams;
import io.micrometer.core.instrument.Tags;
import java.io.IOException;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;

/** Platform to domain: published state, change feed, projection, snapshot recovery. */
@Timeout(60)
class ProjectionTest {
    private TwoDatabases db;

    @BeforeEach
    void databases() {
        db = new TwoDatabases();
    }

    private ProjectionSync sync(ChangeFeed.Source source) {
        return new ProjectionSync(db.domain, source, db.projection(), 2, db.meters);
    }

    private void erase(String id) {
        db.platformTx.executeWithoutResult(tx -> db.streams.erase("reference", "reference.item.state", "item", id));
    }

    /** Fails on the given page read, as a dropped connection or a dead process would. */
    private ChangeFeed.Source failingOnRead(int read) {
        int[] reads = {0};
        return (stream, after, limit, snapshot) -> {
            if (++reads[0] == read) {
                throw new IOException("connection lost");
            }
            return db.feed().read(stream, after, limit, snapshot);
        };
    }

    @Test
    void theProjectionFollowsTheStreamAndKeepsOnlyTheLatestState() throws Exception {
        db.publish("a", "one");
        db.publish("b", "two");
        db.publish("c", "three");
        db.publish("a", "one-new");
        ProjectionSync sync = sync(db.feed());
        assertThat(sync.pull()).isEqualTo(3);
        assertThat(db.copy()).containsExactly("a=one-new", "b=two", "c=three");
        assertThat(sync.pull()).isZero();
        erase("b");
        assertThat(sync.pull()).isEqualTo(1);
        assertThat(db.copy()).containsExactly("a=one-new", "c=three");
        assertThat(db.platformDb.queryForObject("SELECT payload::text FROM global_state WHERE aggregate_id = 'b'",
                String.class)).isEqualTo("{}");
    }

    @Test
    void projectionsToldApartByTagsReportTheirOwnLag() throws Exception {
        db.publish("a", "one");
        db.publish("b", "two");
        db.publish("c", "three");
        ProjectionSync behind = new ProjectionSync(db.domain, failingOnRead(2), db.projection(), 2, db.meters,
                Tags.of("shard", "one"));
        assertThatThrownBy(behind::pull).isInstanceOf(IOException.class);
        new ProjectionSync(db.domain, db.feed(), db.projection(), 2, db.meters, Tags.of("shard", "two")).pull();

        assertThat(db.meters.get("zangar.global.projection.lag").tag("shard", "one").gauge().value()).isEqualTo(1);
        assertThat(db.meters.get("zangar.global.projection.lag").tag("shard", "two").gauge().value()).isZero();
    }

    @Test
    void anOlderStateChangesNothing() throws Exception {
        db.publish("a", "one");
        ChangeFeed.Page old = db.streams.read("reference", 0, 10);
        db.publish("a", "two");
        sync(db.feed()).pull();
        ChangeFeed.Source replay = (stream, after, limit, snapshot) -> new ChangeFeed.Page(old.epoch(), 100,
                after < 100 ? List.of(new ChangeFeed.Change(100, old.changes().getFirst().event())) : List.of());
        assertThat(sync(replay).pull()).isZero();
        assertThat(db.copy()).containsExactly("a=two");
    }

    @Test
    void aCrashBetweenPagesResumesWhereItStopped() throws Exception {
        for (String id : List.of("a", "b", "c", "d", "e")) {
            db.publish(id, id);
        }
        assertThatThrownBy(() -> sync(failingOnRead(2)).pull()).hasMessage("connection lost");
        assertThat(db.copy()).containsExactly("a=a", "b=b");
        assertThat(sync(db.feed()).pull()).isEqualTo(3);
        assertThat(db.copy()).hasSize(5);
    }

    @Test
    void resynchronisationRepairsADamagedProjectionAndSurvivesACrash() throws Exception {
        for (String id : List.of("a", "b", "c", "d", "e")) {
            db.publish(id, id);
        }
        sync(db.feed()).pull();
        erase("e");
        db.domainDb.update("UPDATE item_copy SET label = 'corrupted' WHERE id = 'a'");
        db.domainDb.update("DELETE FROM item_copy WHERE id = 'b'");
        db.domainDb.update("INSERT INTO item_copy VALUES ('ghost', 'ghost')");
        db.domainDb.update("INSERT INTO global_projection VALUES ('reference', 'item', 'ghost', 1, false, 1)");
        sync(db.feed()).resync();
        // The projection is repaired in place: it is never emptied while the snapshot is read.
        assertThat(db.copy()).hasSize(5);
        assertThatThrownBy(() -> sync(failingOnRead(2)).pull()).hasMessage("connection lost");
        assertThat(db.copy()).contains("a=a", "ghost=ghost");
        sync(db.feed()).pull();
        assertThat(db.copy()).containsExactly("a=a", "b=b", "c=c", "d=d");
        assertThat(db.count(db.domainDb, "SELECT count(*) FROM global_cursor WHERE recovering")).isZero();
    }

    @Test
    void aPlatformRestoredFromBackupMakesTheConsumerResynchronise() throws Exception {
        db.publish("a", "one");
        db.publish("b", "two");
        sync(db.feed()).pull();
        // The restored database lost "b" and holds an earlier "a".
        db.platformDb.update("DELETE FROM global_state WHERE aggregate_id = 'b'");
        db.platformDb.update("UPDATE global_state SET version = 1, payload = '{\"label\":\"older\"}'");
        db.platformDb.update("UPDATE global_stream SET head = 1");
        sync(db.feed()).pull();
        assertThat(db.copy()).containsExactly("a=older");
    }

    @Test
    void aNewEpochResynchronisesEvenWhenPositionsHaveCaughtUp() throws Exception {
        db.publish("a", "one");
        sync(db.feed()).pull();
        db.platformDb.update("UPDATE global_state SET version = 1, payload = '{\"label\":\"restored\"}'");
        sync(db.feed()).pull();
        assertThat(db.copy()).containsExactly("a=one");
        db.streams.rotateEpochs();
        sync(db.feed()).pull();
        assertThat(db.copy()).containsExactly("a=restored");
    }

    @Test
    void aNewerContractStopsTheStreamInsteadOfSkipping() {
        db.publish("a", "one");
        db.platformTx.executeWithoutResult(tx -> db.streams.publish(new StateStreams.State("reference",
                "reference.item.state", 2, "item", "b", null, TwoDatabases.label("two"))));
        assertThatThrownBy(() -> sync(db.feed()).pull()).isInstanceOf(ProjectionSync.UnsupportedVersion.class);
        assertThat(db.count(db.domainDb, "SELECT position FROM global_cursor")).isZero();
    }

    @Test
    void aReaderNeverSkipsAPositionThatCommitsLate() throws Exception {
        CountDownLatch published = new CountDownLatch(1);
        CountDownLatch commit = new CountDownLatch(1);
        db.publish("seed", "seed");
        try (var pool = Executors.newFixedThreadPool(2)) {
            Future<?> slow = pool.submit(() -> db.platformTx.executeWithoutResult(tx -> {
                db.streams.publish(StateStreams.State.of("reference", "reference.item.state", "item", "slow",
                        TwoDatabases.label("slow")));
                published.countDown();
                await(commit);
            }));
            published.await();
            Future<?> fast = pool.submit(() -> db.publish("fast", "fast"));
            assertThatThrownBy(() -> fast.get(300, TimeUnit.MILLISECONDS)).isInstanceOf(TimeoutException.class);
            assertThat(db.streams.read("reference", 1, 10).changes()).isEmpty();
            commit.countDown();
            slow.get();
            fast.get();
        }
        assertThat(db.streams.read("reference", 1, 10).changes()).extracting(c -> c.event().aggregateId())
                .containsExactly("slow", "fast");
    }

    @Test
    void publishingOutsideATransactionIsRefused() {
        assertThatThrownBy(() -> db.streams.publish(StateStreams.State.of("reference", "reference.item.state",
                "item", "a", TwoDatabases.label("x")))).isInstanceOf(IllegalStateException.class);
    }

    @Test
    void aResynchronisationTellsAnOrphanApartFromATombstone() throws Exception {
        for (String id : List.of("kept", "erased", "lost")) {
            db.publish(id, id);
        }
        List<String> removed = new java.util.ArrayList<>();
        List<String> orphans = new java.util.ArrayList<>();
        ProjectionHandler handler = new ProjectionHandler() {
            private final ProjectionHandler copy = db.projection();

            @Override
            public String stream() {
                return "reference";
            }

            @Override
            public void upsert(Envelope state, JdbcTemplate jdbc) {
                copy.upsert(state, jdbc);
            }

            @Override
            public void remove(String type, String id, JdbcTemplate jdbc) {
                removed.add(id);
                copy.remove(type, id, jdbc);
            }

            @Override
            public void orphan(String type, String id, JdbcTemplate jdbc) {
                orphans.add(id);
            }
        };
        ProjectionSync sync = new ProjectionSync(db.domain, db.feed(), handler, 2, db.meters);
        sync.pull();
        erase("erased");
        db.platformDb.update("DELETE FROM global_state WHERE aggregate_id = 'lost'");
        sync.resync();
        sync.pull();
        assertThat(removed).containsExactly("erased");
        assertThat(orphans).containsExactly("lost");
        assertThat(db.copy()).containsExactly("kept=kept", "lost=lost");
        // Forgotten by the projection, so a second resynchronisation does not report it again.
        sync.resync();
        sync.pull();
        assertThat(orphans).containsExactly("lost");
    }

    @Test
    void concurrentPullsOfOneStreamApplyEveryStateOnce() throws Exception {
        for (int i = 0; i < 40; i++) {
            db.publish("item-" + i, "x");
        }
        CountDownLatch start = new CountDownLatch(1);
        int applied = 0;
        try (var pool = Executors.newFixedThreadPool(3)) {
            List<Future<Integer>> pulls = new java.util.ArrayList<>();
            for (int i = 0; i < 3; i++) {
                pulls.add(pool.submit(() -> {
                    start.await();
                    return sync(db.feed()).pull();
                }));
            }
            start.countDown();
            for (Future<Integer> pull : pulls) {
                applied += pull.get();
            }
        }
        assertThat(applied).isEqualTo(40);
        assertThat(db.copy()).hasSize(40);
    }


    private static void await(CountDownLatch latch) {
        try {
            latch.await();
        } catch (InterruptedException e) {
            throw new IllegalStateException(e);
        }
    }
}
