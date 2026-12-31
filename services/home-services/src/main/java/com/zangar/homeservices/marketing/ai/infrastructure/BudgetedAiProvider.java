package com.zangar.homeservices.marketing.ai.infrastructure;

import com.zangar.homeservices.marketing.ai.domain.AiBudget;
import com.zangar.homeservices.marketing.ai.domain.AiProvider;
import com.zangar.homeservices.marketing.ai.domain.InjectionGuard;
import com.zangar.homeservices.marketing.domain.providers.SpendLedger;
import java.util.function.LongSupplier;

/**
 * The gate in front of every paid call, including retries. It removes phone numbers, e-mail addresses and keys from the text
 * before it leaves the service, reserves the worst case within the owner's monthly AI limit (0 allows nothing) and corrects the
 * reservation to the real cost. A reservation stays when the outcome is unknown.
 */
final class BudgetedAiProvider implements AiProvider {
    static final String BUCKET = "ai";

    private final AiProvider delegate;
    private final AiBudget.Price price;
    private final int maxOutputTokens;
    private final SpendLedger ledger;
    private final LongSupplier monthlyLimitMicroUsd;

    BudgetedAiProvider(AiProvider delegate, AiBudget.Price price, int maxOutputTokens, SpendLedger ledger,
                       LongSupplier monthlyLimitMicroUsd) {
        this.delegate = delegate;
        this.price = price;
        this.maxOutputTokens = maxOutputTokens;
        this.ledger = ledger;
        this.monthlyLimitMicroUsd = monthlyLimitMicroUsd;
    }

    @Override
    public String id() {
        return delegate.id();
    }

    @Override
    public Result complete(Request r) throws AiProviderException {
        Request safe = new Request(r.purpose(), r.promptId(), r.promptVersion(), r.model(), r.system(),
                InjectionGuard.redact(r.user()), r.maxOutputTokens(), r.timeout());
        // One token per character is above what any of the providers counts.
        long worst = AiBudget.cost(price, (long) safe.system().length() + safe.user().length(), maxOutputTokens);
        if (!ledger.reserve(BUCKET, worst, monthlyLimitMicroUsd.getAsLong())) {
            throw new AiProviderException("ai_budget_exhausted", false);
        }
        try {
            Result result = delegate.complete(safe);
            ledger.adjust(BUCKET, AiBudget.cost(price, result.inputTokens(), result.outputTokens()) - worst);
            return result;
        } catch (AiProviderException e) {
            if (e.getMessage().startsWith("provider_http_4")) ledger.adjust(BUCKET, -worst);
            throw e;
        }
    }
}
