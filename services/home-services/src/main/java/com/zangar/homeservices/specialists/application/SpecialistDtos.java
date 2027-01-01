package com.zangar.homeservices.specialists.application;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

public final class SpecialistDtos {
    private SpecialistDtos() {}

    public record CreateSpecialist(@NotBlank @Size(max = 120) String name, @Size(max = 128) String memberSubject) {}

    public record LinkSpecialist(@NotBlank @Size(max = 128) String memberSubject) {}

    /**
     * Partner-visible specialist: identity/link state plus the partner-editable profile fields (all optional, may be null).
     * {@code inviteStatus} is pending/expired while an unlinked invitation is outstanding (B13), null otherwise.
     * {@code restricted} is the platform-level temporary restriction (ref 8, ADR-011), set only by Control.
     */
    /** Control's global specialists list row: identity, tenant, verification/link state (no Keycloak subject). */
    public record ControlSpecialistView(UUID id, String name, UUID partnerId, String partnerName,
                                        boolean linked, boolean active, boolean verified, boolean restricted,
                                        String createdAt, String phone,
                                        String specialtyRu, String specialtyKk, String specialtyEn,
                                        boolean available, String city, Double rating, long reviews) {}

    public record SpecialistView(UUID id, String name, boolean linked, boolean active, boolean available,
                                 String phone, String specialtyRu, String specialtyKk, String specialtyEn, Integer experienceYears,
                                 String inviteStatus, boolean verified, boolean restricted) {}

    /** B13 invite input: the partner invites a master by phone; specialty/experience stay optional. */
    public record InviteSpecialist(@NotBlank @Size(max = 120) String name,
                                   @NotBlank @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone,
                                   @Size(max = 80) String specialtyRu, @Size(max = 80) String specialtyKk,
                                   @Size(max = 80) String specialtyEn,
                                   @Min(0) @Max(60) Integer experienceYears) {}

    /** The partner adds a specialist by name; linking a login account stays with Control. Profile fields are optional. */
    public record PartnerCreateSpecialist(@NotBlank @Size(max = 120) String name,
                                          @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone,
                                          @Size(max = 80) String specialtyRu, @Size(max = 80) String specialtyKk,
                                          @Size(max = 80) String specialtyEn,
                                          @Min(0) @Max(60) Integer experienceYears) {}

    /** Editable fields of a specialist. A null optional field leaves the stored value unchanged. */
    public record UpdateSpecialist(@NotBlank @Size(max = 120) String name, @NotNull Boolean active, @NotNull Boolean available,
                                   @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone,
                                   @Size(max = 80) String specialtyRu, @Size(max = 80) String specialtyKk,
                                   @Size(max = 80) String specialtyEn,
                                   @Min(0) @Max(60) Integer experienceYears) {}

    /** Whole days off (YYYY-MM-DD, Asia/Almaty), both ends included. */
    public record TimeOffInput(@NotNull java.time.LocalDate startsOn, @NotNull java.time.LocalDate endsOn) {}

    public record TimeOff(UUID id, java.time.LocalDate startsOn, java.time.LocalDate endsOn) {}

    /** One working day; times are HH:mm in Asia/Almaty. */
    public record ScheduleDay(@NotNull @Min(1) @Max(7) Integer weekday,
                              @NotBlank @Pattern(regexp = "([01]\\d|2[0-3]):[0-5]\\d") String start,
                              @NotBlank @Pattern(regexp = "([01]\\d|2[0-3]):[0-5]\\d") String end) {}

    /** An empty list means no schedule: every day within each offer's own hours. */
    public record Schedule(@NotNull @Size(max = 7) List<@NotNull @jakarta.validation.Valid ScheduleDay> days) {}

    /** What the specialist sees: the company's working days and their own weekly hours. Empty own days: no personal limit. */
    public record ProSchedule(List<ScheduleDay> days, List<ScheduleDay> ownDays) {}

    /**
     * The calling specialist's own profile: the company is named by the server (never chosen by the client),
     * {@code ratingAvg} is the mean of Control-published reviews on the specialist's completed jobs (null without any).
     */
    public record ProMeView(UUID id, String name, String partnerName, boolean active, boolean available,
                            BigDecimal ratingAvg, int publishedReviews, int totalReviews, int completedJobs,
                            String specialtyRu, String specialtyKk, String specialtyEn, boolean verified,
                            Integer experienceYears) {}

    /** The specialist toggles only their own availability for new assignments. */
    public record AvailabilityInput(@NotNull Boolean available) {}
}
