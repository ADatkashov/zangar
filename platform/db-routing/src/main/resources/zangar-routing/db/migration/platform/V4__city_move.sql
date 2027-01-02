-- City moves between shards of a domain: each shard gets a permanent slot, so their sequences never issue the same
-- id (docs/database/CITY_MOVE_RUNBOOK.md). Slot 0 is the domain's first shard, which owns the reference tables.
ALTER TABLE physical_shard ADD COLUMN sequence_slot smallint CHECK (sequence_slot BETWEEN 0 AND 63);
CREATE UNIQUE INDEX physical_shard_sequence_slot ON physical_shard (domain_code, sequence_slot);
