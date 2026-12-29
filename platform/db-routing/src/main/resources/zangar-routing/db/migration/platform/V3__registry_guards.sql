-- Guards of the shard registry. V2 is taken by the shared shard infrastructure, so numbering continues at 3.

-- The city key every domain already derives (Home Services V89, Beauty V15): UUID v3 of 'zangar:city:<slug>', equal to
-- Java's UUID.nameUUIDFromBytes. A city with any other id could never be routed, so the registry refuses it.
CREATE FUNCTION city_id_of(p_slug text) RETURNS uuid LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE AS $$
    SELECT (substr(h, 1, 12) || '3' || substr(h, 14, 3) || to_hex((('x' || substr(h, 17, 1))::bit(4)::integer & 3) | 8)
            || substr(h, 18))::uuid
    FROM (SELECT md5('zangar:city:' || p_slug) AS h) x
$$;
ALTER TABLE city ADD CONSTRAINT city_id_derived CHECK (id = city_id_of(slug));

-- Only the reference scheme the router resolves; anything else could be a password typed into the column.
ALTER TABLE physical_shard ADD CONSTRAINT physical_shard_env_secret_refs CHECK (
    username_secret_ref ~ '^env:[A-Z][A-Z0-9_]*$' AND password_secret_ref ~ '^env:[A-Z][A-Z0-9_]*$');

-- Who changed what in the registry. Rows are written by triggers only and can never be changed or removed.
CREATE TABLE registry_audit (
    id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_name text        NOT NULL,
    operation  text        NOT NULL,
    old_row    jsonb,
    new_row    jsonb,
    changed_by text        NOT NULL,
    changed_at timestamptz NOT NULL DEFAULT current_timestamp
);

-- SECURITY DEFINER: a role that may edit the registry needs no right to write (and so to forge) audit rows.
CREATE FUNCTION record_registry_change() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp AS $$
BEGIN
    INSERT INTO registry_audit (table_name, operation, old_row, new_row, changed_by)
    VALUES (TG_TABLE_NAME, TG_OP, CASE WHEN TG_OP <> 'INSERT' THEN to_jsonb(OLD) END,
            CASE WHEN TG_OP <> 'DELETE' THEN to_jsonb(NEW) END, session_user);
    RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION record_registry_change() FROM PUBLIC;

DO $$
DECLARE t text;
BEGIN
    FOREACH t IN ARRAY ARRAY['country', 'region', 'city', 'business_domain', 'domain_database', 'physical_shard',
                             'logical_shard', 'domain_city_route', 'shard_migration'] LOOP
        EXECUTE format('CREATE TRIGGER %I AFTER INSERT OR UPDATE OR DELETE ON %I '
                       'FOR EACH ROW EXECUTE FUNCTION record_registry_change()', t || '_audit', t);
    END LOOP;
    -- TRUNCATE skips row triggers, so it would remove registry data or history without a trace.
    FOREACH t IN ARRAY ARRAY['country', 'region', 'city', 'business_domain', 'domain_database', 'physical_shard',
                             'logical_shard', 'domain_city_route', 'shard_migration', 'shard_migration_event',
                             'routing_history', 'registry_audit'] LOOP
        EXECUTE format('CREATE TRIGGER %I BEFORE TRUNCATE ON %I FOR EACH STATEMENT EXECUTE FUNCTION append_only()',
                       t || '_no_truncate', t);
    END LOOP;
END $$;
CREATE TRIGGER registry_audit_append_only BEFORE UPDATE OR DELETE ON registry_audit
    FOR EACH ROW EXECUTE FUNCTION append_only();
CREATE TRIGGER shard_migration_event_append_only BEFORE UPDATE OR DELETE ON shard_migration_event
    FOR EACH ROW EXECUTE FUNCTION append_only();
