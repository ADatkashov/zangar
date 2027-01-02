package com.zangar.beauty.appointment.domain;

import com.zangar.beauty.web.ApiException;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import java.util.function.Function;
import org.springframework.http.HttpStatus;

/** The services of one visit; price and time are sums computed here, never taken from a client. */
public record Visit(List<ServiceContext> services) {
    private static final int MAX_DURATION_MINUTES = 480;
    private static final int MAX_TITLE = 120;

    public static Visit of(List<ServiceContext> services) {
        Visit visit = new Visit(List.copyOf(services));
        if (services.stream().map(ServiceContext::partnerId).distinct().count() != 1) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "services_from_different_salons",
                    "All services must belong to one salon");
        }
        if (services.stream().mapToLong(ServiceContext::durationMinutes).sum() > MAX_DURATION_MINUTES
                || services.stream().mapToLong(ServiceContext::priceFromTenge).sum() > Integer.MAX_VALUE) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "visit_too_long", "The selected services do not fit one visit");
        }
        return visit;
    }

    public ServiceContext primary() { return services.getFirst(); }
    public UUID partnerId() { return primary().partnerId(); }
    public ZoneId zone() { return primary().zone(); }
    public int durationMinutes() { return services.stream().mapToInt(ServiceContext::durationMinutes).sum(); }
    public int bufferMinutes() { return services.stream().mapToInt(ServiceContext::bufferMinutes).sum(); }
    public int occupiedMinutes() { return durationMinutes() + bufferMinutes(); }
    public int priceFromTenge() { return services.stream().mapToInt(ServiceContext::priceFromTenge).sum(); }

    public String priceType() {
        return services.stream().anyMatch(s -> "from".equals(s.priceType())) ? "from" : "fixed";
    }

    /** Summary title of the visit; null when the first service has no title in that language. */
    public String title(Function<ServiceContext, String> language) {
        if (language.apply(primary()) == null || language.apply(primary()).isBlank()) return null;
        String joined = String.join(" + ", services.stream()
                .map(s -> language.apply(s) == null || language.apply(s).isBlank() ? s.titleRu() : language.apply(s))
                .toList()).strip();
        return joined.length() <= MAX_TITLE ? joined : joined.substring(0, MAX_TITLE - 1).strip() + "…";
    }
}
