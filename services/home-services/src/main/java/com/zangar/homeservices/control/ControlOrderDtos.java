package com.zangar.homeservices.control;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** Control orders list (036-038): server-side paging, filters, client identity and the problem flag. */
final class ControlOrderDtos {
    private ControlOrderDtos() {}

    /** problemReason is "dispute" (an open dispute) or "overdue" (a live order whose slot passed more than two hours ago). */
    record OrderRow(UUID id, String orderNumber, String status, String serviceTitle, UUID offerId, String city, UUID categoryId,
                    String partnerName, UUID specialistId, String specialistName, String clientName, String clientSubject,
                    OffsetDateTime slot, OffsetDateTime createdAt, String street, String apartment, Double latitude, Double longitude,
                    Integer priceFrom, String currency, boolean problem, String problemReason) {}

    record OrderPage(int page, int size, long total, long problems, List<OrderRow> items) {}
}
