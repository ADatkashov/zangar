package com.zangar.beauty.appointment.domain;

public record ReviewInput(Integer rating, Boolean punctual, Boolean quality, Boolean tidy, String comment) {}
