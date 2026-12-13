-- Photos can now be reserved against a support request id the client generated but has not created yet
-- (attachments at appeal creation, ref 42): the client-generated id is known up front, reservations are
-- owner-scoped and expire after 24 h (purged on the next reservation for that id), and creation attaches
-- them atomically or not at all. Dropping the FK is what makes reserve-before-create possible; ownership
-- is still enforced in the service layer (a reservation against somebody else's existing request is 404).
ALTER TABLE thread_photo DROP CONSTRAINT thread_photo_support_request_id_fkey;
