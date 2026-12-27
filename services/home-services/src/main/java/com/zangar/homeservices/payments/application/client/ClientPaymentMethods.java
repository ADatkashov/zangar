package com.zangar.homeservices.payments.application.client;

import com.zangar.homeservices.payments.application.client.ClientPaymentViews.MethodView;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.domain.PaymentProvider;
import com.zangar.homeservices.payments.infrastructure.NonePaymentProvider;
import com.zangar.homeservices.payments.infrastructure.PaymentMethodRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** The consumer's saved cards. */
@Service
public class ClientPaymentMethods {
    private final PaymentProvider provider;
    private final PaymentModes modes;
    private final PaymentMethodRepository cards;

    ClientPaymentMethods(PaymentProvider provider, PaymentModes modes, PaymentMethodRepository cards) {
        this.provider = provider;
        this.modes = modes;
        this.cards = cards;
    }

    private void ensureSeedMethods(String consumer) {
        if (!"mock".equals(provider.id())) return;
        if (cards.count(consumer) > 0) return;
        Object[][] seeds = {{"Kaspi.kz", "4587", true}, {"Halyk Bank", "1123", false}, {"Банковская карта", "0002", false}};
        for (Object[] s : seeds) {
            cards.addTestCard(consumer, s[0], s[1], s[2]);
        }
    }

    /** The card to charge: the chosen one, else the preferred one. Runs in the caller's transaction. */
    PaymentMethodRepository.SavedCard chargeable(String consumer, UUID methodId) {
        ensureSeedMethods(consumer);
        if (methodId != null) {
            return cards.find(consumer, methodId)
                    .orElseThrow(() -> notFound("payment_method_not_found", "Payment method not found"));
        }
        return cards.preferred(consumer)
                .orElseThrow(() -> notFound("payment_method_not_found", "No payment method available"));
    }

    @Transactional
    public List<MethodView> methods(String consumer) {
        // Direct mode has no saved cards: nothing to list, nothing seeded.
        if (modes.direct()) return List.of();
        ensureSeedMethods(consumer);
        return cards.list(consumer);
    }

    @Transactional
    public MethodView createMethod(String consumer, String brand, String last4) {
        if (modes.direct()) {
            throw new ApiException(HttpStatus.CONFLICT, "payment_mode_direct", "Saved cards are not used with direct payment");
        }
        if ("none".equals(provider.id())) throw NonePaymentProvider.unavailable();
        ensureSeedMethods(consumer);
        long count = cards.count(consumer);
        UUID id = UUID.randomUUID();
        cards.add(id, consumer, provider.id(), brand.strip(), last4, count == 0);
        return cards.byId(id).orElseThrow(() -> notFound("payment_method_not_found", "Payment method not found"));
    }

    @Transactional
    public void deleteMethod(String consumer, UUID methodId) {
        if (cards.delete(consumer, methodId) == 0) throw notFound("payment_method_not_found", "Payment method not found");
    }
}
