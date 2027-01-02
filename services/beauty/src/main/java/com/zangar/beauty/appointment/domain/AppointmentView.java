package com.zangar.beauty.appointment.domain;

import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

public record AppointmentView(
        UUID id,
        String appointmentNumber,
        String status,
        UUID serviceId,
        String serviceTitle,
        UUID partnerId,
        String partnerName,
        String city,
        UUID specialistId,
        String specialistName,
        String priceType,
        int priceFromTenge,
        String currency,
        int durationMinutes,
        int bufferMinutes,
        OffsetDateTime slotStart,
        OffsetDateTime slotEnd,
        int version,
        OffsetDateTime createdAt,
        OffsetDateTime updatedAt,
        OffsetDateTime completionConfirmedAt,
        String consumerCancelReason,
        String addressText,
        BigDecimal latitude,
        BigDecimal longitude,
        String paymentStatus,
        String paymentMethod,
        boolean reviewed,
        List<AppointmentItem> items,
        /** Only the salon and the assigned specialist receive the three contact fields; otherwise null. */
        String clientName,
        String clientPhoneMasked,
        String clientContactSource,
        /** {@code app}: booked by the client; {@code salon}: entered by the salon. */
        String source,
        /** The salon promo code on this visit, if any, and what it takes off {@code priceFromTenge}. */
        String promoCode,
        int discountTenge,
        /** What is due to the salon: the last accepted final amount, else {@code priceFromTenge}, less the discount. */
        int payableTenge,
        /** The salon's final amount for a "from" price and the client's answer to it; null until proposed. */
        Integer finalPriceTenge,
        String finalPriceStatus,
        Integer agreedPriceTenge,
        /** When the salon confirmed the request, and when a specialist was assigned; null if it never happened as a step. */
        OffsetDateTime confirmedAt,
        OffsetDateTime assignedAt) {

    public AppointmentView withItems(List<AppointmentItem> added) {
        return new AppointmentView(id, appointmentNumber, status, serviceId, serviceTitle, partnerId, partnerName, city,
                specialistId, specialistName, priceType, priceFromTenge, currency, durationMinutes, bufferMinutes,
                slotStart, slotEnd, version, createdAt, updatedAt, completionConfirmedAt, consumerCancelReason,
                addressText, latitude, longitude, paymentStatus, paymentMethod, reviewed, added,
                clientName, clientPhoneMasked, clientContactSource, source,
                promoCode, discountTenge, payableTenge, finalPriceTenge, finalPriceStatus, agreedPriceTenge, confirmedAt, assignedAt);
    }

    public AppointmentView withoutClientContact() {
        return new AppointmentView(id, appointmentNumber, status, serviceId, serviceTitle, partnerId, partnerName, city,
                specialistId, specialistName, priceType, priceFromTenge, currency, durationMinutes, bufferMinutes,
                slotStart, slotEnd, version, createdAt, updatedAt, completionConfirmedAt, consumerCancelReason,
                addressText, latitude, longitude, paymentStatus, paymentMethod, reviewed, items,
                null, null, null, source,
                promoCode, discountTenge, payableTenge, finalPriceTenge, finalPriceStatus, agreedPriceTenge, confirmedAt, assignedAt);
    }
}
