package com.zangar.homeservices.partners.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

public final class PartnerDtos {
    private PartnerDtos() {}

    public record CreatePartner(@NotBlank @Size(max = 120) String name, @NotBlank @Size(max = 128) String memberSubject) {}

    public record PartnerView(UUID id, String name) {}

    /** Control's companies list row: tenant profile plus activity counters (no personal data). */
    public record ControlPartnerView(UUID id, String name, String tradeName, String city, String phone,
                                     String createdAt, long services, long orders, long specialists) {}

    /**
     * The caller's company profile as the Business app shows it. Editable fields come from the partner row
     * (backfilled from the ACTIVE application at V26); legal identity fields stay read-only from the approved
     * application. {@code city}/{@code sector} are slugs, resolved to labels by the client via setup options.
     */
    public record PartnerProfileView(String tradeName, String legalName, String city, String sector,
                                     String description, String address, String phone, String whatsapp, String status, boolean hasLogo) {}

    /** Editable company profile fields; the same constraints as the onboarding profile step. Legal data never travels here. */
    public record PartnerProfileInput(@jakarta.validation.constraints.NotBlank @jakarta.validation.constraints.Size(max = 120) String tradeName,
                                      @jakarta.validation.constraints.NotBlank @jakarta.validation.constraints.Size(max = 300) String description,
                                      @jakarta.validation.constraints.NotBlank @jakarta.validation.constraints.Size(max = 40) String city,
                                      @jakarta.validation.constraints.NotBlank @jakarta.validation.constraints.Size(max = 240) String address,
                                      @jakarta.validation.constraints.NotBlank @jakarta.validation.constraints.Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone,
                                      @jakarta.validation.constraints.Pattern(regexp = "\\+[1-9][0-9]{7,14}") String whatsapp) {}

    /**
     * Partner-visible aggregates of one own specialist, computed from stored rows only: completed and live jobs,
     * Control-published reviews on those completed jobs and their rounded average (null without any published review).
     */
    public record TeamEmployee(UUID id, long completed, BigDecimal rating, long published) {}
    public record TeamStatsView(int activeEmployees, long completedOrders, Long revenueTenge, BigDecimal ratingAvg,
                                List<Long> dailyCompleted, List<TeamEmployee> employees, int busy, int free, int inactive) {
        /** For a role without FINANCE_READ: the counters without the money. */
        public TeamStatsView withoutRevenue() {
            return new TeamStatsView(activeEmployees, completedOrders, null, ratingAvg, dailyCompleted, employees, busy, free, inactive);
        }
    }

    public record SpecialistStatsView(UUID specialistId, long completedOrders, long activeOrders,
                                      long publishedReviews, java.math.BigDecimal ratingAvg) {}

    /**
     * Order counters of one own service, computed from stored bookings only. Views/conversion are
     * deliberately absent: the service records no view events, so there is nothing honest to count.
     */
    public record ServiceStatsView(UUID serviceId, long ordersTotal, long completedOrders, long activeOrders,
                                   long cancelledOrders, long declinedOrders) {}

    /** A person belonging to a business, as the Business app lists them. */
    public record Member(String id, String role, OffsetDateTime joinedAt, UUID specialistId) {}

    /** One row of the membership audit Control reads. */
    public record Entry(long id, String actor, String action, String target, String role, OffsetDateTime occurredAt) {}

    /** A pending invitation. {@code delivery} says whether anything was sent out of band. */
    public record InviteView(UUID id, String phone, String role, OffsetDateTime expiresAt, String delivery) {}
}
