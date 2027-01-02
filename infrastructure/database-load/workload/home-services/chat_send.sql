-- OrderChatService.send and the reader's receipt: a new message in a random order that has a specialist.
\set i random(1, :bookings)
\set key random(1, 1000000000000000)
BEGIN;
SELECT id AS booking, specialist_id, consumer_subject FROM (
  (SELECT id, specialist_id, consumer_subject FROM booking_request
     WHERE id >= md5('hs-book-' || :i)::uuid AND specialist_id IS NOT NULL ORDER BY id LIMIT 1)
  UNION ALL
  (SELECT id, specialist_id, consumer_subject FROM booking_request WHERE specialist_id IS NOT NULL ORDER BY id LIMIT 1)) b LIMIT 1 \gset
SELECT id, client_message_id, seq, author_role, body, created_at FROM order_chat_message
  WHERE booking_id = CAST(:booking AS uuid) AND author_subject = 'lt-chat-' || :key AND client_message_id = md5('lt-cm-' || :key)::uuid;
SELECT count(*) FROM order_chat_message WHERE booking_id = CAST(:booking AS uuid);
SELECT count(*) FROM order_chat_message WHERE booking_id = CAST(:booking AS uuid) AND author_subject = 'lt-chat-' || :key
  AND created_at > current_timestamp - interval '1 minute';
INSERT INTO order_chat_message(id, client_message_id, booking_id, specialist_id, author_role, author_subject, body)
VALUES (md5('lt-m-' || :key)::uuid, md5('lt-cm-' || :key)::uuid, CAST(:booking AS uuid), CAST(:specialist_id AS uuid), 'consumer',
        'lt-chat-' || :key, 'load message');
SELECT coalesce(min(seq) FILTER (WHERE specialist_id = CAST(:specialist_id AS uuid)), max(seq) + 1, 0)
  FROM order_chat_message WHERE booking_id = CAST(:booking AS uuid);
INSERT INTO order_chat_receipt AS r (booking_id, subject, reader_role, delivered_seq, read_seq)
SELECT CAST(:booking AS uuid), 'lt-chat-' || :key, 'consumer', max(seq), max(seq)
  FROM order_chat_message WHERE booking_id = CAST(:booking AS uuid) HAVING count(*) > 0
ON CONFLICT (booking_id, subject) DO UPDATE
   SET delivered_seq = greatest(r.delivered_seq, excluded.delivered_seq),
       read_seq = greatest(r.read_seq, excluded.read_seq), updated_at = clock_timestamp()
 WHERE r.delivered_seq < excluded.delivered_seq OR r.read_seq < excluded.read_seq;
COMMIT;
