package com.zangar.homeservices.disputes.application;

import java.util.List;
import java.util.UUID;

/** Control dispute screens 067-073. The client side is a subject (link to the client card), never a phone or e-mail. */
public final class ControlDisputeDtos {
    private ControlDisputeDtos() {}

    public record Row(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String partnerName, String specialistName,
               String reason, String status, String descriptionPreview, String createdAt, String resolvedAt, long ageHours,
               long messages, long photos, String priceType, Integer priceFrom, String currency) {}

    public record Counts(long open, long resolved, long rejected, long cancelled) {}

    public record Page(long total, Counts counts, List<Row> items) {}

    public record Evidence(UUID photoId, UUID messageId, String authorRole, String contentType, int sizeBytes, String createdAt) {}

    /** {@code commissionTenge} and {@code partnerPayableTenge} come from the settlement ledger and are null without FINANCE_READ. */
    public record Payment(UUID intentId, String status, String provider, int amountTenge, int refundedTenge, int refundableTenge, String currency,
                   Integer commissionTenge, Integer partnerPayableTenge, String mode) {
        Payment withoutSettlement() {
            return new Payment(intentId, status, provider, amountTenge, refundedTenge, refundableTenge, currency, null, null, mode);
        }
    }

    public record Detail(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String partnerName, String specialistName,
                  String clientSubject, String reason, String description, String status, String resolution, String resolvedBy,
                  String resolvedByName, String createdAt, String resolvedAt, String orderStatus, String priceType, Integer priceFrom,
                  String currency, String slot, Payment payment, long messages, List<Evidence> evidence,
                  long clientDisputes, long partnerDisputes, String openedBy) {
        public Detail withoutSettlement() {
            return payment == null ? this : new Detail(id, bookingId, orderNumber, serviceTitle, partnerName, specialistName, clientSubject, reason,
                    description, status, resolution, resolvedBy, resolvedByName, createdAt, resolvedAt, orderStatus, priceType, priceFrom, currency,
                    slot, payment.withoutSettlement(), messages, evidence, clientDisputes, partnerDisputes, openedBy);
        }
    }

    /**
     * Outcome of a decision. {@code refundedTenge} is the amount returned in the same transaction (0 when none);
     * {@code returnRequestedTenge} is what the business was asked to return for a direct payment.
     */
    public record Decision(Detail dispute, int refundedTenge, boolean replayed, int returnRequestedTenge) {}
}
