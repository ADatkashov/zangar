-- Money committed to paid providers per UTC month: tiyn for message channels, micro-USD for the bucket 'ai'. Totals only,
-- no recipient and no content.
CREATE TABLE mkt_provider_usage (
    bucket     text   NOT NULL CHECK (bucket IN ('sms', 'email', 'whatsapp', 'ai')),
    month      date   NOT NULL,
    used_units bigint NOT NULL DEFAULT 0 CHECK (used_units >= 0),
    operations bigint NOT NULL DEFAULT 0 CHECK (operations >= 0),
    PRIMARY KEY (bucket, month)
);
