package com.zangar.homeservices.jobs.application;

import com.zangar.homeservices.jobs.application.JobDtos.EstimateLineInput;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;

/** Order execution report (refs 24/25): work stages, the master comment and the estimate revision request. */
public final class WorkReportDtos {
    private WorkReportDtos() {}

    public record StageView(UUID id, int position, String title, String status, String createdAt, String startedAt, String doneAt) {}

    public record MasterComment(String comment, String updatedBy, String updatedAt) {}

    /** Stages in order plus the current master comment (null until one is written). Photos stay on the photo endpoints. */
    public record WorkReport(List<StageView> stages, MasterComment masterComment) {}

    public record AddStage(@NotBlank @Size(max = 80) String title) {}

    /** Either field may be sent; a stage only moves forward: pending, in_progress, done. */
    public record UpdateStage(@Size(max = 80) String title, @Pattern(regexp = "pending|in_progress|done") String status) {}

    public record SetMasterComment(@NotBlank @Size(max = 500) String comment) {}

    /** Full replacement of an open estimate: the amount must equal the sum of the line items when lines are sent. The kind never changes. */
    public record ReviseEstimate(@NotBlank @Size(max = 120) String title, @NotNull @Min(1) @Max(10000000) Integer amountTenge,
                                 @Size(max = 500) String note, @Size(max = 50) List<@NotNull @Valid EstimateLineInput> lines) {}
}
