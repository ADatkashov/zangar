-- ControlAppointmentRepository: event history of one appointment.
\set i random(1, :visits)
SELECT action, from_status, to_status, actor_role, detail, created_at
FROM appointment_event WHERE appointment_id = md5('bt-visit-' || :i)::uuid ORDER BY id;
