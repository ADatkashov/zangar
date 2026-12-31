package com.zangar.beauty.payment.domain;

import java.util.UUID;

/** The appointment a payment belongs to, as far as payment rules care. */
public record PaymentContext(UUID appointmentId, String consumer, String appointmentStatus, int amountTenge,
                             String priceType, int priceFromTenge, Integer finalPriceTenge, String finalPriceStatus, Integer agreedPriceTenge) {}
