-- A visit priced "from": the salon proposes the final amount and the client confirms it. Until then what is due
-- stays the booked price. The amounts are gross, before a promo discount.
ALTER TABLE appointment_request
    ADD COLUMN final_price_tenge integer CHECK (final_price_tenge >= 0),
    ADD COLUMN final_price_status text CHECK (final_price_status IN ('proposed', 'accepted', 'declined')),
    ADD CONSTRAINT appointment_request_final_price_check
        CHECK ((final_price_tenge IS NULL) = (final_price_status IS NULL));
