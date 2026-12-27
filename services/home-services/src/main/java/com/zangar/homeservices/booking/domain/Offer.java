package com.zangar.homeservices.booking.domain;

import java.time.LocalTime;
import java.util.UUID;

/** The part of a service offer that booking depends on. */
public record Offer(UUID id, UUID partnerId, String title, int slotMinutes, LocalTime workStart, LocalTime workEnd,
                    String city, String priceType, int priceFrom, String currency, String imageKey) {}
