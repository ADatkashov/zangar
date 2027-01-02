package com.zangar.homeservices.payments.application.client;

import com.zangar.homeservices.payments.application.DirectPaymentViews.HistoryEntry;
import com.zangar.homeservices.payments.application.DirectPaymentViews.MethodOption;
import com.zangar.homeservices.payments.application.DirectPaymentViews.ReturnView;
import com.zangar.homeservices.payments.application.IntentView;
import java.util.List;
import java.util.UUID;

/** What the client app reads about its payments. */
public final class ClientPaymentViews {
    private ClientPaymentViews() {}

    public record Config(String mode, boolean savedMethodsSupported) {}

    public record Options(String mode, UUID orderId, Integer amountTenge, String currency, boolean payable, String blockedReason,
                   String partnerName, List<MethodOption> methods, Integer grossTenge, int discountTenge, String promoCode, boolean promoCodes) {}

    public record Detail(IntentView payment, List<HistoryEntry> history, List<ReturnView> returns) {}

    public record MethodView(UUID id, String provider, String brand, String last4, boolean isDefault) {}

    public record Created(IntentView view, boolean created) {}
}
