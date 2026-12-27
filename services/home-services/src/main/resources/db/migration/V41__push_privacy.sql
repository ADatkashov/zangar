-- Push privacy: hide order details (number, service, time) in the notification text. Expand-only.
ALTER TABLE notification_preference ADD COLUMN hide_details boolean NOT NULL DEFAULT false;
