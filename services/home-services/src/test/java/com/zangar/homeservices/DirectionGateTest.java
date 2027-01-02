package com.zangar.homeservices;

import com.zangar.homeservices.featureflags.application.DirectionGate;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import static org.assertj.core.api.Assertions.assertThat;

class DirectionGateTest {
    @ParameterizedTest
    @CsvSource({
            "GET, services/{id}/slots", "GET, me/catalog/services/{id}/reviews", "GET, me/favorites", "GET, me/favorite-masters",
            "PUT, me/catalog/masters/{id}/favorite", "POST, booking-requests",
            "POST, booking-requests/{id}/reschedule", "POST, partner/booking-requests/{id}/reschedule",
            "PUT, me/order-drafts/{serviceId}", "POST, me/order-photos", "POST, partner/specialists/invite",
            "PUT, partner/schedule", "POST, business-onboarding/invitation/accept", "PUT, pro/availability"})
    void newBusinessNeedsTheDirection(String method, String path) {
        assertThat(DirectionGate.requiresDirection(method, "/api/v1/" + path)).isTrue();
    }

    @ParameterizedTest
    @CsvSource({
            "GET, booking-requests", "POST, booking-requests/{id}/cancel", "POST, booking-requests/{id}/review",
            "POST, booking-requests/{id}/chat/messages", "POST, me/orders/{id}/payment-intents",
            "POST, partner/booking-requests/{id}/confirm", "POST, partner/orders/{id}/payment/confirm",
            "POST, pro/jobs/{id}/complete", "POST, pro/jobs/{id}/reschedule-request", "DELETE, me/favorites/{serviceId}",
            "DELETE, partner/invitations/{id}", "DELETE, pro/jobs/{id}/photos/{photoId}", "GET, partner/services", "GET, business-onboarding",
            "POST, control/booking-requests/{id}/reschedule", "POST, control/services", "GET, me/geo/cities"})
    void servingAnExistingOrderAndControlStayOpen(String method, String path) {
        assertThat(DirectionGate.requiresDirection(method, "/api/v1/" + path)).isFalse();
    }
}
