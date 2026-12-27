package com.zangar.homeservices.payments.api.webhook;

import com.zangar.homeservices.payments.application.IntentView;
import com.zangar.homeservices.payments.application.PaymentWebhookService;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
class PaymentWebhookController {
    private final PaymentWebhookService webhooks;

    PaymentWebhookController(PaymentWebhookService webhooks) {
        this.webhooks = webhooks;
    }

    /**
     * Signed PSP callback. Deliberately no {@code @PreAuthorize}: the caller is a payment provider,
     * authenticated by the HMAC signature (see {@code PaymentWebhookSignature}) and permitted only for
     * this path in {@code SecurityConfig}. The authorization guard test exempts exactly this path.
     */
    @PostMapping("/payments/webhooks/{provider}")
    IntentView webhook(@PathVariable String provider,
                       @RequestHeader(value = "X-Zangar-Signature", required = false) String signature,
                       @RequestBody(required = false) String rawBody) {
        return webhooks.applyWebhook(provider, signature, rawBody == null ? "" : rawBody);
    }
}
