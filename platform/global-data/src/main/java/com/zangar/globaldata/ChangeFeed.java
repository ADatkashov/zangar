package com.zangar.globaldata;

import java.util.List;
import java.util.UUID;

/** Reads of a published stream. A position orders the current states of its aggregates. */
public final class ChangeFeed {
    public static final int MAX_PAGE = 500;

    private ChangeFeed() { }

    public record Change(long position, Envelope event) { }

    public record Page(UUID epoch, long head, List<Change> changes) { }

    @FunctionalInterface
    public interface Source {
        /** States above {@code after} in position order. {@code snapshot} marks a resynchronisation read. */
        Page read(String stream, long after, int limit, boolean snapshot) throws Exception;
    }
}
