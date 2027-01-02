-- Event history of one order: OrdersRepository.events, BookingEventRepository.partnerTimeline and timeline.
\set i random(1, :bookings)
SELECT action, to_status, created_at, actor_role, detail FROM booking_event
WHERE booking_id = md5('hs-book-' || :i)::uuid AND action NOT LIKE 'photo\_%' ORDER BY id;
SELECT action, from_status, to_status, actor_role, created_at, reason_code FROM booking_event WHERE booking_id = md5('hs-book-' || :i)::uuid ORDER BY id;
SELECT action, to_status, created_at FROM booking_event WHERE booking_id = md5('hs-book-' || :i)::uuid ORDER BY id;
