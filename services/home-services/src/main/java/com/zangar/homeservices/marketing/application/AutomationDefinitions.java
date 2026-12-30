package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import org.springframework.http.HttpStatus;
import com.zangar.homeservices.marketing.application.AutomationModels.Action;
import com.zangar.homeservices.marketing.application.AutomationModels.Definition;
import com.zangar.homeservices.marketing.domain.AutomationConditions;
import com.zangar.homeservices.marketing.domain.AutomationTrigger;
import com.zangar.homeservices.marketing.infrastructure.AutomationTriggerRepository.Query;

/** Validates a definition and turns it into the evaluation of its trigger. */
final class AutomationDefinitions {
    static final int DEFAULT_MAX_AGE_DAYS = 30;
    static final int MAX_DELAY_MINUTES = 43_200;

    private AutomationDefinitions() {}

    static String actionType(AutomationTrigger trigger) {
        return trigger.subject() == AutomationTrigger.SubjectType.CONSUMER ? "push" : "task";
    }

    /** Refuses anything invalid; the result is the evaluation at {@code now}. */
    static Query query(Definition d, OffsetDateTime now) {
        if (d == null || d.trigger() == null || d.action() == null || d.conditions() == null) {
            throw invalid("A definition needs trigger, conditions and action");
        }
        AutomationTrigger trigger = AutomationTrigger.of(d.trigger()).orElseThrow(() -> invalid("Unknown trigger"));
        if (!trigger.available()) throw invalid("Trigger is unavailable: " + trigger.unavailableReason());
        boolean inactive = trigger == AutomationTrigger.INACTIVE_CUSTOMER;
        if (inactive != (d.inactiveDays() != null)) throw invalid("inactiveDays is required for inactive_customer and only for it");
        if (inactive && (d.inactiveDays() < 7 || d.inactiveDays() > 730)) throw invalid("inactiveDays must be 7..730");
        int maxAge = d.maxAgeDays() == null ? DEFAULT_MAX_AGE_DAYS : d.maxAgeDays();
        if (maxAge < 1 || maxAge > 365) throw invalid("maxAgeDays must be 1..365");
        if (delay(d) < 0 || delay(d) > MAX_DELAY_MINUTES) throw invalid("delayMinutes must be 0.." + MAX_DELAY_MINUTES);
        action(trigger, d.action());
        try {
            return new Query(trigger, AutomationConditions.compile(trigger.subject(), d.conditions()), inactive ? d.inactiveDays() : 0, maxAge, now);
        } catch (IllegalArgumentException e) {
            throw invalid(e.getMessage());
        }
    }

    static int delay(Definition d) {
        return d.delayMinutes() == null ? 0 : d.delayMinutes();
    }

    private static void action(AutomationTrigger trigger, Action a) {
        String expected = actionType(trigger);
        if (!expected.equals(a.type())) throw invalid("This trigger supports only the action '" + expected + "'");
        if ("push".equals(expected) && (a.campaignId() == null || a.taskTitle() != null)) throw invalid("A push action needs only a campaignId");
        if ("task".equals(expected) && (a.campaignId() != null || a.taskTitle() == null || a.taskTitle().isBlank() || a.taskTitle().length() > 160)) {
            throw invalid("A task action needs only a taskTitle of 1..160 characters");
        }
    }

    private static ApiException invalid(String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_automation", message);
    }
}
