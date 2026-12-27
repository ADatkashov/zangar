package com.zangar.homeservices.catalog.application;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

/** The two-step image upload exchanged with the apps. */
public final class ImageUploads {
    private ImageUploads() {}

    public record ImageSpec(@NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
                     @NotNull @Min(1) @Max(2097152) Integer sizeBytes,
                     @Pattern(regexp = "^[a-f0-9]{12}$") String revision) {}

    /** [revision] names the uploaded object: every upload gets its own key, so a replacement never overwrites the published cover. */
    public record ImageUpload(String uploadUrl, String expiresAt, String revision) {}
}
