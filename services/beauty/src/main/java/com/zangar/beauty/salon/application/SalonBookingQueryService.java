package com.zangar.beauty.salon.application;

import com.zangar.beauty.appointment.application.SlotsService;
import com.zangar.beauty.appointment.domain.CreateAppointment;
import com.zangar.beauty.appointment.domain.SlotView;
import com.zangar.beauty.appointment.domain.Visit;
import com.zangar.beauty.salon.domain.BookableMaster;
import com.zangar.beauty.salon.domain.NextSlot;
import com.zangar.beauty.salon.domain.SalonDetail;
import com.zangar.beauty.salon.infrastructure.SalonDetailRepository;
import com.zangar.beauty.web.ApiException;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Free time of one salon for guests choosing services; it reveals nothing about other people's bookings. */
@Service
public class SalonBookingQueryService {
    private final SalonDetailRepository details;
    private final SlotsService slots;

    SalonBookingQueryService(SalonDetailRepository details, SlotsService slots) {
        this.details = details;
        this.slots = slots;
    }

    @Transactional(readOnly = true)
    public List<SlotView> slots(UUID salonId, List<UUID> serviceIds, UUID specialistId, LocalDate date) {
        visit(salonId, serviceIds);
        return slots.slots(serviceIds, specialistId, date, true);
    }

    @Transactional(readOnly = true)
    public NextSlot nextSlot(UUID salonId, List<UUID> serviceIds, UUID specialistId) {
        Visit visit = visit(salonId, serviceIds);
        if (specialistId != null) slots.requireSpecialist(salonId, specialistId);
        Map<UUID, Instant> next = slots.nextFree(salonId, visit.zone(), visit.occupiedMinutes(),
                specialistId == null ? List.of() : List.of(specialistId), specialistId == null, serviceIds);
        return new NextSlot(at(next.get(specialistId)));
    }

    /** The masters who perform every chosen service. */
    @Transactional(readOnly = true)
    public List<BookableMaster> masters(UUID salonId, List<UUID> serviceIds) {
        Visit visit = visit(salonId, serviceIds);
        Set<UUID> performing = slots.performing(salonId, serviceIds);
        List<SalonDetail.Master> masters = details.masters(salonId).stream()
                .filter(master -> performing == null || performing.contains(master.id())).toList();
        Map<UUID, Instant> next = slots.nextFree(salonId, visit.zone(), visit.occupiedMinutes(),
                masters.stream().map(SalonDetail.Master::id).toList(), false, serviceIds);
        Map<UUID, SalonDetailRepository.MasterRating> ratings = details.masterRatings(salonId);
        return masters.stream().map(master -> {
            var rating = ratings.get(master.id());
            return new BookableMaster(master.id(), master.name(), master.photoUrl(),
                    rating == null ? null : rating.average(), rating == null ? 0 : rating.count(),
                    at(next.get(master.id())));
        }).toList();
    }

    private Visit visit(UUID salonId, List<UUID> serviceIds) {
        if (details.timezone(salonId).isEmpty()) throw SalonQueryService.notFound();
        Visit visit = slots.loadVisit(CreateAppointment.checkedServices(serviceIds));
        if (!visit.partnerId().equals(salonId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        }
        return visit;
    }

    private static OffsetDateTime at(Instant instant) {
        return instant == null ? null : instant.atOffset(ZoneOffset.UTC);
    }
}
