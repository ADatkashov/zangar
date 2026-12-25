-- iOS devices register for push next to Android ones (FCM delivers to them through APNs). Expand-only: the constraint
-- is widened, existing rows and the 'android' default stay, so the previous application version keeps working.
ALTER TABLE notification_device
    DROP CONSTRAINT notification_device_platform_check,
    ADD CONSTRAINT notification_device_platform_check CHECK (platform IN ('android','ios'));
