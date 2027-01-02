package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.StubProvider;
import com.zangar.homeservices.StubProvider.Answer;
import com.zangar.homeservices.marketing.domain.providers.AdProvider;
import com.zangar.homeservices.marketing.domain.providers.AdProvider.AdCallFailed;
import com.zangar.homeservices.marketing.domain.providers.AdProvider.DraftSource;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider.Delivery;
import com.zangar.homeservices.marketing.domain.providers.MessageProvider.OutboundMessage;
import com.zangar.homeservices.marketing.domain.providers.RecipientDirectory;
import com.zangar.homeservices.marketing.domain.providers.SpendLedger;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** What each live adapter sends and how it reads answers, against a local stub. No real provider is ever called. */
class ProviderAdapterContractTest {
    private final StubProvider stub = new StubProvider();
    private final RecipientDirectory phones = (s, c) -> Optional.of("email".equals(c) ? "a@example.invalid" : "+7 000 000-00-00");

    private static final class Ledger implements SpendLedger {
        long used;

        @Override public boolean reserve(String bucket, long units, long limit) {
            if (used + units > limit) return false;
            used += units;
            return true;
        }

        @Override public void adjust(String bucket, long delta) {
            used += delta;
        }
    }

    private final Ledger ledger = new Ledger();
    private static final OutboundMessage MESSAGE = new OutboundMessage("subject", null, "Title", "Text");

    @AfterEach
    void stop() {
        stub.close();
    }

    private MessageProvider sms(long limitTenge) {
        return new MobizonSmsProvider(new MessagingProperties.Sms(true, "k-sms", "ZANGAR", stub.url(), 2000, limitTenge), ledger, phones);
    }

    @Test void smsSendsOnceAndCountsTheMoney() {
        stub.answers = s -> new Answer(200, "{\"code\":0}");
        assertThat(sms(20).deliver(MESSAGE).delivery()).isEqualTo(Delivery.SENT);
        var request = stub.seen.getFirst();
        assertThat(request.path()).isEqualTo("/service/message/sendsmsmessage");
        assertThat(request.query()).contains("apiKey=k-sms");
        assertThat(request.body()).contains("recipient=70000000000", "text=Text", "from=ZANGAR");
        assertThat(ledger.used).isEqualTo(2000);
        // 20 tenge is one message of 20 tenge: the second is refused before any call.
        assertThat(sms(20).deliver(MESSAGE).reason()).isEqualTo("monthly_limit");
        assertThat(stub.seen).hasSize(1);
    }

    @Test void aZeroLimitAllowsNoCall() {
        assertThat(sms(0).deliver(MESSAGE).reason()).isEqualTo("monthly_limit");
        assertThat(stub.seen).isEmpty();
    }

    @Test void refusalReturnsTheMoneyButAnUnknownOutcomeKeepsIt() {
        stub.answers = s -> new Answer(200, "{\"code\":1}");
        assertThat(sms(100).deliver(MESSAGE).reason()).isEqualTo("provider_rejected");
        assertThat(ledger.used).isZero();
        stub.answers = s -> new Answer(503, "");
        assertThat(sms(100).deliver(MESSAGE).reason()).isEqualTo("provider_rejected");
        assertThat(ledger.used).isEqualTo(2000);
        assertThat(stub.seen).hasSize(2);
    }

    @Test void nobodyWithoutAnAddressIsCharged() {
        var provider = new MobizonSmsProvider(new MessagingProperties.Sms(true, "k", "", stub.url(), 1, 1), ledger,
                (s, c) -> Optional.empty());
        assertThat(provider.deliver(MESSAGE).reason()).isEqualTo("no_address");
        assertThat(stub.seen).isEmpty();
        assertThat(ledger.used).isZero();
    }

    @Test void emailAndWhatsappRequests() {
        stub.answers = s -> new Answer(202, "");
        var email = new SendGridEmailProvider(new MessagingProperties.Email(true, "k-mail", "no-reply@example.invalid", stub.url(), 100, 10),
                ledger, phones);
        assertThat(email.deliver(MESSAGE).delivery()).isEqualTo(Delivery.SENT);
        assertThat(stub.seen.getLast().path()).isEqualTo("/mail/send");
        assertThat(stub.seen.getLast().header("Authorization")).isEqualTo("Bearer k-mail");
        assertThat(stub.seen.getLast().body()).contains("a@example.invalid", "\"subject\":\"Title\"", "text/plain");
        var whatsapp = new WhatsAppCloudProvider(new MessagingProperties.Whatsapp(true, "k-wa", "123", "promo", "kk", stub.url(), 100, 10),
                ledger, phones);
        assertThat(whatsapp.deliver(MESSAGE).delivery()).isEqualTo(Delivery.SENT);
        assertThat(stub.seen.getLast().path()).isEqualTo("/123/messages");
        assertThat(stub.seen.getLast().body()).contains("\"type\":\"template\"", "\"name\":\"promo\"", "\"code\":\"kk\"");
    }

    private static AdProvider.AdDraft draft(AdProvider p) {
        return p.createDraft(new DraftSource(UUID.fromString("00000000-0000-0000-0000-000000000001"), "Spring", List.of("almaty"),
                1000, "h", "b", "2026-01-01T00:00:00Z", "2026-01-02T00:00:00Z", true));
    }

    private static final LocalDate DAY = LocalDate.of(2026, 1, 1);

    @Test void metaCreatesPausedWithoutABudgetAndReadsCost() throws Exception {
        var meta = new MetaAdsProvider(new AdProperties.Meta(true, "k-meta", "42", stub.url()));
        stub.answers = s -> new Answer(200, "POST".equals(s.method()) ? "{\"id\":\"c-1\"}"
                : "{\"data\":[{\"spend\":\"12.50\",\"impressions\":\"100\",\"clicks\":\"4\"}]}");
        assertThat(meta.createPaused(draft(meta))).isEqualTo("c-1");
        assertThat(stub.seen.getLast().path()).isEqualTo("/act_42/campaigns");
        assertThat(stub.seen.getLast().body()).contains("\"status\":\"PAUSED\"").doesNotContain("budget");
        assertThat(meta.costReport(DAY, DAY)).isEqualTo(new AdProvider.CostReport("12.50", 100, 4));
    }

    @Test void tiktokCreatesDisabledAndTreatsNonZeroCodeAsRefusal() throws Exception {
        var tiktok = new TikTokAdsProvider(new AdProperties.TikTok(true, "k-tt", "7", stub.url()));
        stub.answers = s -> new Answer(200, "{\"code\":0,\"data\":{\"campaign_id\":\"t-1\",\"list\":[]}}");
        assertThat(tiktok.createPaused(draft(tiktok))).isEqualTo("t-1");
        assertThat(stub.seen.getLast().header("Access-Token")).isEqualTo("k-tt");
        assertThat(stub.seen.getLast().body()).contains("\"operation_status\":\"DISABLE\"");
        stub.answers = s -> new Answer(200, "{\"code\":40001}");
        assertThatThrownBy(() -> tiktok.createPaused(draft(tiktok))).isInstanceOf(AdCallFailed.class).hasMessage("provider_rejected");
    }

    @Test void googleRefreshesATokenThenCreatesBudgetAndPausedCampaign() throws Exception {
        var google = new GoogleAdsProvider(new AdProperties.Google(true, "id", "secret", "refresh", "dev", "55", "", 1_000_000,
                stub.url(), stub.url() + "/token"));
        stub.answers = s -> new Answer(200, s.path().equals("/token") ? "{\"access_token\":\"at\"}"
                : s.path().endsWith(":search") ? "{\"results\":[{\"metrics\":{\"costMicros\":\"2500000\",\"clicks\":\"2\"}}]}"
                : "{\"results\":[{\"resourceName\":\"customers/55" + s.path().replace(":mutate", "") + "/1\"}]}");
        assertThat(google.createPaused(draft(google))).contains("campaigns");
        assertThat(stub.paths()).containsExactly("POST /token", "POST /customers/55/campaignBudgets:mutate",
                "POST /customers/55/campaigns:mutate");
        assertThat(stub.seen.getLast().header("developer-token")).isEqualTo("dev");
        assertThat(stub.seen.getLast().body()).contains("\"status\":\"PAUSED\"");
        assertThat(google.costReport(DAY, DAY).spend()).isEqualTo("2.500000");
    }

    @Test void yandexOnlyReportsCost() throws Exception {
        var yandex = new YandexAdsProvider(new AdProperties.Yandex(true, "k-ya", "", stub.url()));
        stub.answers = s -> new Answer(200, "15.30\t200\t5\n");
        assertThat(yandex.costReport(DAY, DAY)).isEqualTo(new AdProvider.CostReport("15.30", 200, 5));
        stub.answers = s -> new Answer(202, "");
        assertThatThrownBy(() -> yandex.costReport(DAY, DAY)).hasMessage("report_not_ready");
        assertThatThrownBy(() -> yandex.createPaused(draft(yandex))).hasMessage("not_supported");
    }

    @Test void aLostAnswerWhileCreatingIsAnUnknownOutcome() {
        var meta = new MetaAdsProvider(new AdProperties.Meta(true, "k", "1", stub.url()));
        stub.answers = s -> new Answer(500, "");
        assertThatThrownBy(() -> meta.createPaused(draft(meta)))
                .satisfies(e -> assertThat(((AdCallFailed) e).outcomeUnknown()).isTrue());
    }
}
