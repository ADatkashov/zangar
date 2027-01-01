package com.zangar.homeservices.jobs.application;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;

/** Estimates and evidence photos of a job. */
public final class JobDtos {
    private JobDtos() {}

    public record ProposeEstimate(@NotBlank @Pattern(regexp = "estimate|extra") String kind, @NotBlank @Size(max = 120) String title,
                                  @NotNull @Min(1) @Max(10000000) Integer amountTenge, @Size(max = 500) String note,
                                  @Size(max = 50) List<@NotNull @jakarta.validation.Valid EstimateLineInput> lines) {}

    /** One priced position of an estimate: integer tenge, the total is qty * unit price. */
    public record EstimateLineInput(@NotBlank @Pattern(regexp = "service|material") String kind,
                                    @NotBlank @Size(max = 120) String title,
                                    @NotNull @Min(1) @Max(100000) Integer qty,
                                    @Size(max = 20) String unit,
                                    @NotNull @Min(1) @Max(10000000) Integer unitPriceTenge) {}

    public record EstimateLineView(UUID id, String kind, String title, int qty, String unit, int unitPriceTenge, int lineTotalTenge, int position) {}

    /** A price the customer could see before the open estimate was revised. */
    public record EstimateRevisionView(int revision, String title, int amountTenge, String note, List<EstimateLineView> lines,
                                       String replacedAt) {}

    public record EstimateView(UUID id, UUID bookingId, String kind, String title, int amountTenge, String note, String status,
                               String createdAt, String decidedAt, List<EstimateLineView> lines, int revision, String revisedAt,
                               List<EstimateRevisionView> previousRevisions) {}

    public record RequestPhoto(@NotBlank @Pattern(regexp = "before|after|evidence") String kind,
                               @NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
                               @NotNull @Min(1) @Max(10485760) Integer sizeBytes) {}

    public record PhotoView(UUID id, UUID bookingId, String kind, String contentType, int sizeBytes, String status, String createdAt) {}

    public record PhotoUpload(PhotoView photo, String uploadUrl, String expiresAt) {}
}
