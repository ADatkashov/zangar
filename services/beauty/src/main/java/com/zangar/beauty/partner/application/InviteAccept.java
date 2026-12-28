package com.zangar.beauty.partner.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record InviteAccept(@NotBlank @Size(max = 40) String code) {}
