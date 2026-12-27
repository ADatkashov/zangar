package com.zangar.homeservices;

import com.zangar.homeservices.media.domain.PhotoStorage;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Support requests end to end: customer creates (idempotent), Control answers once, customer reads the reply; ownership, limit, roles. */
@SpringBootTest
@AutoConfigureMockMvc
class SupportApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); r.add("zangar.photos.provider", () -> "fake"); }

    static final Set<String> STORED = ConcurrentHashMap.newKeySet();

    @TestConfiguration
    static class Fakes {
        @Bean PhotoStorage fakeStorage() {
            return new PhotoStorage() {
                @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) {
                    return new UploadTarget("https://storage.test/" + key, Instant.parse("2030-01-01T00:00:00Z"));
                }
                @Override public UploadTarget viewUrl(String key) {
                    return new UploadTarget("https://storage.test/view/" + key, Instant.parse("2030-01-01T00:00:00Z"));
                }
                @Override public void deleteImage(String key) { STORED.remove(key); }
                @Override public boolean exists(String key, long sizeBytes) { return STORED.contains(key); }
            };
        }
    }

    @Autowired MockMvc mvc;

    static String user() { return "s-" + UUID.randomUUID().toString().substring(0, 12); }

    static String body(String category, String message) { return "{\"category\":\"" + category + "\",\"message\":\"" + message + "\"}"; }

    @Test void createRetryAnswerAndCustomerSeesReply() throws Exception {
        String u = user();
        UUID id = UUID.randomUUID();
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("app", "  Не открывается экран  ")))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("open")).andExpect(jsonPath("$.message").value("Не открывается экран")).andExpect(jsonPath("$.reply").doesNotExist());
        // A retry returns the stored request, never a duplicate.
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("app", "Не открывается экран")))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/support-requests").with(BookingApiTest.as(u, "consumer"))).andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get("/api/v1/control/support-requests").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + id + "')].message").value("Не открывается экран"));
        mvc.perform(post("/api/v1/control/support-requests/" + id + "/reply").with(BookingApiTest.control()).contentType("application/json").content("{\"reply\":\"Обновите приложение\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("answered"));
        mvc.perform(post("/api/v1/control/support-requests/" + id + "/reply").with(BookingApiTest.control()).contentType("application/json").content("{\"reply\":\"Ещё раз\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_answered"));
        mvc.perform(get("/api/v1/me/support-requests").with(BookingApiTest.as(u, "consumer"))).andExpect(jsonPath("$[0].status").value("answered")).andExpect(jsonPath("$[0].reply").value("Обновите приложение"));
        mvc.perform(get("/api/v1/control/support-requests").with(BookingApiTest.control())).andExpect(jsonPath("$[?(@.id=='" + id + "')].status").value(org.hamcrest.Matchers.hasItem("answered")))
                .andExpect(jsonPath("$[?(@.id=='" + id + "')].consumerSubject").doesNotExist());
        mvc.perform(post("/api/v1/control/support-requests/" + UUID.randomUUID() + "/reply").with(BookingApiTest.control()).contentType("application/json").content("{\"reply\":\"x\"}"))
                .andExpect(status().isNotFound());
    }

    @Test void foreignIdsAndForeignOrdersAreNotFound() throws Exception {
        String a = user(), b = user();
        UUID id = UUID.randomUUID();
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(a, "consumer")).contentType("application/json").content(body("other", "Мой вопрос"))).andExpect(status().isCreated());
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(b, "consumer")).contentType("application/json").content(body("other", "Взлом чужого")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("support_request_not_found"));
        mvc.perform(get("/api/v1/me/support-requests").with(BookingApiTest.as(b, "consumer"))).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as(b, "consumer")).contentType("application/json")
                .content("{\"category\":\"order\",\"bookingId\":\"" + UUID.randomUUID() + "\",\"message\":\"Про заказ\"}")).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("booking_not_found"));
    }

    @Test void validationLimitAndRoles() throws Exception {
        String u = user();
        mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("other", "abc"))).andExpect(status().isBadRequest());
        mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("spam", "Достаточно длинный текст"))).andExpect(status().isBadRequest());
        for (int i = 0; i < 5; i++)
            mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("other", "Вопрос номер " + i))).andExpect(status().isCreated());
        mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("other", "Шестой вопрос")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("support_limit"));
        for (String role : List.of("business", "pro", "control")) {
            mvc.perform(get("/api/v1/me/support-requests").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
            mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as("x-" + role, role)).contentType("application/json").content(body("other", "Вопрос роли"))).andExpect(status().isForbidden());
        }
        for (String role : List.of("consumer", "business", "pro")) {
            mvc.perform(get("/api/v1/control/support-requests").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
            mvc.perform(post("/api/v1/control/support-requests/" + UUID.randomUUID() + "/reply").with(BookingApiTest.as("x-" + role, role)).contentType("application/json").content("{\"reply\":\"x\"}")).andExpect(status().isForbidden());
        }
        mvc.perform(get("/api/v1/me/support-requests")).andExpect(status().isUnauthorized());
    }

    @Test void threadReopensOnCustomerReplyAndReplays() throws Exception {
        String u = user();
        UUID id = UUID.randomUUID();
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(u, "consumer")).contentType("application/json")
                .content(body("order", "Мастер не назначен"))).andExpect(status().isCreated());
        String mine = "/api/v1/me/support-requests/" + id + "/messages";
        mvc.perform(get(mine).with(BookingApiTest.as(u, "consumer"))).andExpect(jsonPath("$.length()").value(0));
        UUID c1 = UUID.randomUUID();
        String c1json = "{\"id\":\"" + c1 + "\",\"body\":\"Заказ 12345, помогите\"}";
        mvc.perform(post(mine).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(c1json))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.authorRole").value("consumer"));
        mvc.perform(post(mine).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(c1json))
                .andExpect(status().isOk());
        mvc.perform(post("/api/v1/control/support-requests/" + id + "/messages").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Проверяем заказ\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.authorRole").value("control"));
        mvc.perform(get("/api/v1/me/support-requests").with(BookingApiTest.as(u, "consumer")))
                .andExpect(jsonPath("$[0].status").value("answered")).andExpect(jsonPath("$[0].reply").value("Проверяем заказ"));
        // a customer follow-up reopens the request; the mirrored reply clears, the thread keeps the history
        mvc.perform(post(mine).with(BookingApiTest.as(u, "consumer")).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Мастер всё ещё не назначен\"}"))
                .andExpect(status().isCreated());
        mvc.perform(get("/api/v1/me/support-requests").with(BookingApiTest.as(u, "consumer")))
                .andExpect(jsonPath("$[0].status").value("open")).andExpect(jsonPath("$[0].reply").doesNotExist());
        mvc.perform(get(mine).with(BookingApiTest.as(u, "consumer")))
                .andExpect(jsonPath("$.length()").value(3)).andExpect(jsonPath("$[2].body").value("Мастер всё ещё не назначен"));
        // the legacy one-shot reply still works from open and lands in the same thread
        mvc.perform(post("/api/v1/control/support-requests/" + id + "/reply").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"reply\":\"Мастер назначен\"}")).andExpect(status().isOk());
        mvc.perform(get("/api/v1/control/support-requests/" + id + "/messages").with(BookingApiTest.control()))
                .andExpect(jsonPath("$.length()").value(4)).andExpect(jsonPath("$[3].body").value("Мастер назначен"));
        // isolation and roles
        String foreign = user();
        mvc.perform(get(mine).with(BookingApiTest.as(foreign, "consumer"))).andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("support_request_not_found"));
        mvc.perform(post(mine).with(BookingApiTest.as(foreign, "consumer")).contentType("application/json").content(c1json)).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/control/support-requests/" + UUID.randomUUID() + "/messages").with(BookingApiTest.control())).andExpect(status().isNotFound());
        mvc.perform(post(mine).with(BookingApiTest.as(u, "business")).contentType("application/json").content(c1json)).andExpect(status().isForbidden());
    }

    @Test void threadPhotoReserveConfirmAttachAndView() throws Exception {
        String u = user();
        UUID id = UUID.randomUUID();
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(u, "consumer")).contentType("application/json")
                .content(body("app", "Экран не открывается"))).andExpect(status().isCreated());
        var r = mvc.perform(post("/api/v1/me/support-requests/" + id + "/photos").with(BookingApiTest.as(u, "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":4096}")).andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        String pid = BookingApiTest.JSON.readTree(r).get("photo").get("id").asString();
        mvc.perform(post("/api/v1/me/support-requests/" + id + "/photos/" + pid + "/confirm").with(BookingApiTest.as(u, "consumer")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("not_uploaded"));
        STORED.add("support-photos/" + id + "/" + pid);
        mvc.perform(post("/api/v1/me/support-requests/" + id + "/photos/" + pid + "/confirm").with(BookingApiTest.as(u, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("uploaded"));
        String other = user();
        String photoPath = "/support-requests/" + id + "/photos/" + pid;
        mvc.perform(post("/api/v1/me" + photoPath + "/confirm").with(BookingApiTest.as(other, "consumer")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("support_request_not_found"));
        mvc.perform(get("/api/v1/control" + photoPath + "/view").with(BookingApiTest.as(u, "consumer")))
                .andExpect(status().isForbidden());
        // an unknown photo refuses the whole message (nothing is kept)
        mvc.perform(post("/api/v1/me/support-requests/" + id + "/messages").with(BookingApiTest.as(u, "consumer")).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Смотрите фото\",\"photoIds\":[\"" + UUID.randomUUID() + "\"]}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_photos"));
        mvc.perform(post("/api/v1/me/support-requests/" + id + "/messages").with(BookingApiTest.as(u, "consumer")).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Смотрите фото\",\"photoIds\":[\"" + pid + "\"]}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.photos.length()").value(1)).andExpect(jsonPath("$.photos[0].id").value(pid));
        mvc.perform(get("/api/v1/me/support-requests/" + id + "/photos/" + pid + "/view").with(BookingApiTest.as(u, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.url").value("https://storage.test/view/support-photos/" + id + "/" + pid));
        mvc.perform(get("/api/v1/control/support-requests/" + id + "/photos/" + pid + "/view").with(BookingApiTest.control())).andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/support-requests/" + id + "/photos/" + pid + "/view").with(BookingApiTest.as(user(), "consumer"))).andExpect(status().isNotFound());
    }

    @Test void creationAttachesPhotosReservedBeforeCreateAtomically() throws Exception {
        String u = user();
        UUID id = UUID.randomUUID();
        // Reserve + confirm against the client-generated id BEFORE the request exists (attachments at creation).
        var r = mvc.perform(post("/api/v1/me/support-requests/" + id + "/photos").with(BookingApiTest.as(u, "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":4096}")).andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        String pid = BookingApiTest.JSON.readTree(r).get("photo").get("id").asString();
        STORED.add("support-photos/" + id + "/" + pid);
        mvc.perform(post("/api/v1/me/support-requests/" + id + "/photos/" + pid + "/confirm").with(BookingApiTest.as(u, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("uploaded"));
        String withPhoto = "{\"category\":\"app\",\"message\":\"Сломался экран при оплате\",\"photoIds\":[\"" + pid + "\"]}";
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(withPhoto))
                .andExpect(status().isCreated());
        // The opening message carries the photo; a replayed create does not duplicate it.
        mvc.perform(get("/api/v1/me/support-requests/" + id + "/messages").with(BookingApiTest.as(u, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].body").value("Сломался экран при оплате"))
                .andExpect(jsonPath("$[0].photos.length()").value(1)).andExpect(jsonPath("$[0].photos[0].id").value(pid));
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(withPhoto))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/support-requests/" + id + "/messages").with(BookingApiTest.as(u, "consumer")))
                .andExpect(jsonPath("$.length()").value(1));
        // Reserving against somebody else's existing request is indistinguishable from a missing one.
        mvc.perform(post("/api/v1/me/support-requests/" + id + "/photos").with(BookingApiTest.as(user(), "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":4096}")).andExpect(status().isNotFound());
        // A bogus photo id rolls the whole creation back: no request is persisted and a fixed retry works.
        UUID id2 = UUID.randomUUID();
        String bad = "{\"category\":\"app\",\"message\":\"Не работает кнопка\",\"photoIds\":[\"" + UUID.randomUUID() + "\"]}";
        mvc.perform(put("/api/v1/me/support-requests/" + id2).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(bad))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_photos"));
        mvc.perform(get("/api/v1/me/support-requests/" + id2 + "/messages").with(BookingApiTest.as(u, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(put("/api/v1/me/support-requests/" + id2).with(BookingApiTest.as(u, "consumer")).contentType("application/json")
                .content(body("app", "Не работает кнопка"))).andExpect(status().isCreated());
    }
}
