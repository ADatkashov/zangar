-- A visit priced "from": the salon proposes a final amount and the client answers it. What is due is the last
-- amount the client accepted, else the booked price; a newer proposal or a refusal leaves it as it was.
-- The amounts are gross, before a promo discount.
ALTER TABLE appointment_request
    ADD COLUMN final_price_tenge integer CHECK (final_price_tenge >= 0),
    ADD COLUMN final_price_status text CHECK (final_price_status IN ('proposed', 'accepted', 'declined')),
    ADD COLUMN agreed_price_tenge integer CHECK (agreed_price_tenge >= 0),
    ADD CONSTRAINT appointment_request_final_price_check
        CHECK ((final_price_tenge IS NULL) = (final_price_status IS NULL));
