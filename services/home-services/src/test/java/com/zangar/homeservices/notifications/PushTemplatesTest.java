package com.zangar.homeservices.notifications;

import static org.junit.jupiter.api.Assertions.*;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import org.junit.jupiter.api.Test;

class PushTemplatesTest {
    private static final Instant NOW = Instant.parse("2026-12-19T06:00:00Z"); // 11:00 Almaty
    private static final OffsetDateTime TOMORROW_10 = OffsetDateTime.parse("2026-12-20T10:00:00+05:00");
    private static final String[] LOCALES = {"ru", "kk", "en"};

    /** Every (app, action) the triggers/worker can produce, i.e. the audited event set. */
    private static final String[][] EVENTS = {
        {"client", "confirm,decline,auto_decline,assign,accept,depart,arrive,start,complete,cancel,reschedule,estimate_proposed,estimate_withdrawn,photo_uploaded,dispute_resolved,dispute_rejected,dispute_message,support_message,visit_due"},
        {"business", "create,decision_due,cancel,reschedule,reschedule_requested,accept,depart,arrive,start,complete,estimate_approved,estimate_rejected,completion_confirmed,review,problem_reported,dispute_opened,dispute_resolved,dispute_rejected,dispute_message,support_message"},
        {"pro", "assign,reschedule,cancel,work_due,estimate_approved,estimate_rejected,completion_confirmed,review,problem_reported,dispute_opened,dispute_resolved,dispute_rejected,dispute_message,support_message"},
        {"control", "dispute_opened,problem_reported,application_submitted,dispute_message,support_message"},
    };

    private static PushContent render(String app, String action, String locale, String order, String service, OffsetDateTime slot,
                                      String status, boolean hide) {
        return PushTemplates.render(new PushTemplates.Facts("home", app, action, locale, order, service, slot, status, hide, NOW));
    }

    @Test void everyAuditedEventHasTemplateInEveryLocaleWithSpecificTitle() {
        for (String[] e : EVENTS)
            for (String action : e[1].split(",")) {
                assertTrue(PushTemplates.has("home", e[0], action), e[0] + "/" + action);
                for (String l : LOCALES) {
                    var c = render(e[0], action, l, "Z-100001", "Электрик", TOMORROW_10, "confirmed", false);
                    assertNotEquals("ZANGAR", c.title(), e[0] + "/" + action + "/" + l);
                    assertFalse(c.body().isBlank());
                    assertFalse(c.body().matches(".*[{}\\[\\]].*"), "raw placeholder: " + c.body());
                    assertTrue(c.body().contains("Z-100001") || c.body().length() > 10, c.body());
                }
            }
    }

    @Test void clientConfirmedRendersOrderServiceAndRelativeTime() {
        var c = render("client", "confirm", "ru", "Z-100001", "Электрик", TOMORROW_10, null, false);
        assertEquals("Заказ подтверждён", c.title());
        assertEquals("Заказ №Z-100001 «Электрик» подтверждён. Визит завтра в 10:00.", c.body());
        assertEquals("zangar_orders", c.category());
        assertTrue(c.high());
    }

    @Test void localisedKazakhAndEnglish() {
        assertEquals("Тапсырыс расталды", render("client", "confirm", "kk", "Z-1", "X", TOMORROW_10, null, false).title());
        assertEquals("Order confirmed", render("client", "confirm", "en", "Z-1", "X", TOMORROW_10, null, false).title());
        assertTrue(render("client", "confirm", "en", "Z-1", "X", TOMORROW_10, null, false).body().contains("tomorrow at 10:00"));
        // Unknown locale falls back to Russian.
        assertEquals("Заказ подтверждён", render("client", "confirm", "de", "Z-1", "X", TOMORROW_10, null, false).title());
        assertEquals("Заказ подтверждён", render("client", "confirm", null, "Z-1", "X", TOMORROW_10, null, false).title());
    }

    @Test void missingOptionalDataLeavesNoHolesOrPlaceholders() {
        var c = render("client", "confirm", "ru", null, null, null, null, false);
        assertEquals("Заказ подтверждён.", c.body());
        var pro = render("pro", "assign", "ru", "Z-7", null, null, null, false);
        assertEquals("Вам назначен заказ №Z-7.", pro.body());
        var blank = render("business", "create", "ru", "  ", "", null, null, false);
        assertEquals("Поступил заказ. Подтвердите или отклоните.", blank.body());
    }

    @Test void dateWording() {
        assertEquals("сегодня в 18:30", PushTemplates.when(OffsetDateTime.parse("2026-12-19T18:30:00+05:00"), NOW, "ru"));
        assertEquals("21 декабря в 09:00", PushTemplates.when(OffsetDateTime.parse("2026-12-21T09:00:00+05:00"), NOW, "ru"));
        assertEquals("ертең сағат 10:00", PushTemplates.when(TOMORROW_10, NOW, "kk"));
        assertEquals("Dec 25 at 09:00", PushTemplates.when(OffsetDateTime.parse("2026-12-25T09:00:00+05:00"), NOW, "en"));
        // The service zone, not the caller's offset, decides the day.
        assertEquals("завтра в 02:00", PushTemplates.when(OffsetDateTime.parse("2026-12-19T21:00:00Z"), NOW, "ru"));
    }

    @Test void privacyModeShowsNoOrderServiceOrTime() {
        for (String[] e : EVENTS)
            for (String action : e[1].split(","))
                for (String l : LOCALES) {
                    var c = render(e[0], action, l, "Z-100001", "Электрик", TOMORROW_10, "confirmed", true);
                    assertEquals("ZANGAR", c.title());
                    assertFalse((c.title() + c.body()).contains("100001"), action);
                    assertFalse((c.title() + c.body()).contains("Электрик"), action);
                    assertFalse(c.body().matches(".*\\d{2}:\\d{2}.*"), action);
                }
    }

    @Test void neverRendersAddressesPhonesNamesOrAmounts() {
        // Facts has no such fields; a service title is the only free text, and it is the catalog title.
        var fields = java.util.Arrays.stream(PushTemplates.Facts.class.getRecordComponents()).map(r -> r.getName()).toList();
        for (String forbidden : List.of("street", "apartment", "phone", "name", "price", "amount", "note", "detail"))
            assertTrue(fields.stream().noneMatch(f -> f.toLowerCase().contains(forbidden)), forbidden);
    }

    @Test void internalPhotoStepIsSilentForClientOnly() {
        assertTrue(PushTemplates.silent("home", "client", "photo_requested"));
        assertFalse(PushTemplates.silent("home", "client", "confirm"));
    }

    @Test void unknownEventGetsNeutralTextNotRawKey() {
        var c = render("client", "totally_new", "en", "Z-1", "X", null, null, false);
        assertEquals("ZANGAR", c.title());
        assertEquals("Order update. Open the app.", c.body());
        assertFalse(PushTemplates.has("beauty", "client", "confirm"), "other domains register their own catalogue");
    }

    @Test void statusLabelRendersAndUnknownStatusIsDropped() {
        assertTrue(render("business", "depart", "ru", "Z-1", "X", null, "en_route", false).body().contains("Статус: специалист в пути."));
        assertFalse(render("business", "depart", "ru", "Z-1", "X", null, "weird", false).body().contains("Статус"));
    }
}
