-- Control: analytics report templates (096) and platform maintenance state (117). Expand-only: new tables.
-- Changes are audited through the existing control_configuration_event (no competing audit table).

-- Saved report parameters. Parameters are validated by the service on save and again on use.
CREATE TABLE analytics_report_template (
    id          uuid PRIMARY KEY,
    name        text        NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 80),
    report_type text        NOT NULL CHECK (report_type IN ('orders', 'finance', 'business')),
    params      jsonb       NOT NULL CHECK (jsonb_typeof(params) = 'object' AND pg_column_size(params) <= 2000),
    created_by  text        NOT NULL CHECK (length(created_by) BETWEEN 1 AND 128),
    created_at  timestamptz NOT NULL DEFAULT current_timestamp
);
CREATE UNIQUE INDEX uq_analytics_report_template_name ON analytics_report_template (lower(btrim(name)));

-- One row (id = 1): the manual maintenance switch and an optional planned window. Maintenance is in force when the switch is on
-- or now is inside the planned window; Control and PSP webhooks are never blocked (see MaintenanceFilter).
CREATE TABLE platform_maintenance (
    id               smallint    PRIMARY KEY CHECK (id = 1),
    enabled          boolean     NOT NULL DEFAULT false,
    message          text        CHECK (message IS NULL OR length(message) <= 300),
    window_starts_at timestamptz,
    window_ends_at   timestamptz,
    window_reason    text        CHECK (window_reason IS NULL OR window_reason IN ('planned_update', 'database', 'infrastructure', 'other')),
    updated_by       text        NOT NULL DEFAULT 'system' CHECK (length(updated_by) BETWEEN 1 AND 128),
    updated_at       timestamptz NOT NULL DEFAULT current_timestamp,
    CONSTRAINT platform_maintenance_window CHECK (
        (window_starts_at IS NULL) = (window_ends_at IS NULL)
        AND (window_starts_at IS NULL) = (window_reason IS NULL)
        AND (window_starts_at IS NULL OR window_ends_at > window_starts_at))
);
INSERT INTO platform_maintenance (id) VALUES (1);
