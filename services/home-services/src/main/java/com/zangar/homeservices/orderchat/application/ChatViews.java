package com.zangar.homeservices.orderchat.application;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

public final class ChatViews {
    private ChatViews() {}

    public record Message(UUID id, UUID clientMessageId, long seq, String authorRole, String body, OffsetDateTime createdAt) {}

    /**
     * One page, oldest first.
     *
     * @param hasMore      older messages exist (or newer ones when the page was asked with {@code after})
     * @param canPost      the caller may write now
     * @param closedReason completed, cancelled, declined or no_specialist when not {@code canPost}; null otherwise
     * @param unread       messages of the other side after the caller's read marker; 0 for Control
     * @param deliveredUpTo the other side's app has received every message up to this sequence number
     * @param readUpTo     the other side has read every message up to this sequence number
     * @param markersFrom  {@code deliveredUpTo} and {@code readUpTo} say nothing about messages before this sequence number
     *                     (they were held with a previous specialist)
     * @param myReadSeq    the caller's own read marker
     */
    public record Chat(List<Message> messages, boolean hasMore, boolean canPost, String closedReason, int unread,
                       long deliveredUpTo, long readUpTo, long markersFrom, long myReadSeq) {}

    public record NewMessage(@NotNull UUID clientMessageId, @NotBlank @Size(max = 1000) String body) {}

    /** Either marker may be omitted; reading implies delivery. */
    public record Receipts(@Min(1) Long delivered, @Min(1) Long read) {}

    public record Posted(Message message, boolean created) {}
}
