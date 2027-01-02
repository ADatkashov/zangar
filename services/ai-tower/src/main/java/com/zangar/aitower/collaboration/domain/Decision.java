package com.zangar.aitower.collaboration.domain;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record Decision(UUID id, Category category, String question, String context, List<String> options,
                       String recommendation, String initiator, String responsible, UUID taskId, String answer,
                       String rationale, String decidedBy, Instant createdAt, Instant decidedAt) {

    /** Who answers what. Money, legal obligations and Production launches are always the owner's. */
    public enum Category {
        TECHNICAL("ZANGAR-CTO"), PRODUCT("ZANGAR-CPO"), ORGANIZATION("ZANGAR-COO"), DATABASE("ZANGAR-DB"),
        DESIGN("ZANGAR-FIGMA"), SECURITY("ZANGAR-SECURITY"), HOME_SERVICES("ZANGAR-HOME-SERVICES"),
        BEAUTY("ZANGAR-BEAUTY"), STRATEGY("ZANGAR-CEO"), BUDGET("OWNER"), LEGAL("OWNER"), PRODUCTION("OWNER");

        private final String responsible;

        Category(String responsible) {
            this.responsible = responsible;
        }

        public String responsible() {
            return responsible;
        }
    }

    /** Case, spacing and punctuation do not make a question new. */
    public static String questionKey(Category category, String question) {
        return category.name() + ':' + question.toLowerCase(java.util.Locale.ROOT).replaceAll("[^\\p{L}\\p{N}]+", " ").strip();
    }
}
