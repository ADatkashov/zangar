-- Editable company profile of an approved partner (B14). Partners created directly by Control had nowhere to store
-- these fields; partners onboarded through an application carry them on the ACTIVE application row. The columns
-- live on partner now (the tenant row every partner endpoint already resolves), backfilled from ACTIVE applications;
-- the application columns stay in sync through the profile endpoint for the moderation timeline.
ALTER TABLE partner
    ADD COLUMN trade_name text,
    ADD COLUMN description text CHECK (char_length(description) <= 300),
    ADD COLUMN city text REFERENCES city (slug),
    ADD COLUMN address text,
    ADD COLUMN phone text,
    ADD COLUMN whatsapp text;

UPDATE partner p
SET trade_name = a.trade_name, description = a.description, city = a.city,
    address = a.address, phone = a.phone, whatsapp = a.whatsapp
FROM business_application a
WHERE a.partner_id = p.id AND a.status = 'ACTIVE';
