package com.zangar.beauty.appointment.infrastructure;

import static com.zangar.beauty.catalog.domain.Languages.localized;

import com.zangar.beauty.appointment.domain.AppointmentItem;
import com.zangar.beauty.appointment.domain.AppointmentView;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/** Adds the booked services to appointment views with one query per response. */
@Component
class AppointmentItemRows {
    private final JdbcClient jdbc;

    AppointmentItemRows(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    Optional<AppointmentView> attach(Optional<AppointmentView> view, String language) {
        return view.map(found -> attach(List.of(found), language).getFirst());
    }

    List<AppointmentView> attach(List<AppointmentView> views, String language) {
        if (views.isEmpty()) return views;
        Map<UUID, List<AppointmentItem>> items = new HashMap<>();
        jdbc.sql("""
                        SELECT appointment_id, service_id, title_ru, title_kk, title_en, price_type, price_from_tenge,
                               duration_minutes, buffer_minutes
                        FROM appointment_item WHERE appointment_id IN (:ids) ORDER BY appointment_id, position
                        """)
                .param("ids", views.stream().map(AppointmentView::id).toList())
                .query((rs, i) -> items.computeIfAbsent(rs.getObject("appointment_id", UUID.class), id -> new ArrayList<>())
                        .add(new AppointmentItem(
                                rs.getObject("service_id", UUID.class),
                                localized(language, rs.getString("title_ru"), rs.getString("title_kk"), rs.getString("title_en")),
                                rs.getString("price_type"),
                                rs.getInt("price_from_tenge"),
                                rs.getInt("duration_minutes"),
                                rs.getInt("buffer_minutes"))))
                .list();
        return views.stream().map(view -> view.withItems(items.getOrDefault(view.id(), List.of()))).toList();
    }
}
