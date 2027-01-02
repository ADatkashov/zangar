package com.zangar.beauty.salon.domain;

import java.time.LocalDate;
import java.util.UUID;

/** A published review without any trace of its author; only the date of writing is shown. */
public record PublicReview(
        UUID id, int rating, Boolean punctual, Boolean quality, Boolean tidy, String comment,
        String serviceTitle, String specialistName, LocalDate createdOn) {}
