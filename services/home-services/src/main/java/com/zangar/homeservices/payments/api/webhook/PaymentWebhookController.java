package com.zangar.homeservices.payments.api.webhook;

import com.zangar.homeservices.payments.application.IntentView;
import com.zangar.homeservices.payments.application.PaymentWebhookService;
import com.zangar.homeservices.shared.ShardBodyRouting;
import com.zangar.homeservices.web.ApiException;
import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
class PaymentWebhookController {
    static final int MAX_BODY_BYTES = 64 * 1024;
    private final PaymentWebhookService webhooks;

    private final ShardBodyRouting routing;

    PaymentWebhookController(PaymentWebhookService webhooks, ShardBodyRouting routing) {
        this.webhooks = webhooks;
        this.routing = routing;
    }

    /**
     * Signed PSP callback. Deliberately no {@code @PreAuthorize}: the caller is a payment provider,
     * authenticated by the HMAC signature (see {@code PaymentWebhookSignature}) and permitted only for
     * this path in {@code SecurityConfig}. The authorization guard test exempts exactly this path.
     */
    @PostMapping("/payments/webhooks/{provider}")
    IntentView webhook(@PathVariable String provider,
                       @RequestHeader(value = "X-Zangar-Signature", required = false) String signature,
                       HttpServletRequest request) throws IOException {
        String body = boundedBody(request);
        routing.bindPayment(request, body);
        return webhooks.applyWebhook(provider, signature, body);
    }

    /** The caller is anonymous until the signature is checked, so the body is never buffered beyond the cap. */
    private static String boundedBody(HttpServletRequest request) throws IOException {
        if (request.getContentLengthLong() > MAX_BODY_BYTES) throw tooLarge();
        byte[] body = request.getInputStream().readNBytes(MAX_BODY_BYTES + 1);
        if (body.length > MAX_BODY_BYTES) throw tooLarge();
        String charset = request.getCharacterEncoding();
        return new String(body, charset == null ? StandardCharsets.UTF_8 : Charset.forName(charset));
    }

    private static ApiException tooLarge() {
        return new ApiException(HttpStatus.CONTENT_TOO_LARGE, "payload_too_large", "Request body is too large");
    }
}
