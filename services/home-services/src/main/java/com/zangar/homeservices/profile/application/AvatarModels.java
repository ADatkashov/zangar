package com.zangar.homeservices.profile.application;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import java.util.UUID;

/** Reserving an avatar upload. */
public final class AvatarModels {
    private AvatarModels() {}

    public record AvatarInput(@NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
                       @NotNull @Min(1) @Max(10485760) Integer sizeBytes) {}

    public record AvatarUpload(UUID id, String uploadUrl, String expiresAt) {}
}
