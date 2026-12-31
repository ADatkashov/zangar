package com.zangar.homeservices.booking.infrastructure;

/** What Control's switches allow to be ordered. Applies to a {@code service_offer} row read without an alias. */
final class OfferAvailability {
    static final String SQL = """
            EXISTS (SELECT 1 FROM city ci WHERE ci.slug = service_offer.city AND ci.active)
              AND (service_offer.category_id IS NULL OR EXISTS (SELECT 1 FROM service_category sc
                    WHERE sc.id = service_offer.category_id AND sc.active AND (sc.cities IS NULL OR service_offer.city = ANY(sc.cities))))""";

    private OfferAvailability() {}
}
