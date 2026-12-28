-- CR-09 / T16 / AC-03: a retried or replayed transfer request must never pay twice.
-- Each caller (token subject) may use an Idempotency-Key once. The unique index makes
-- the database the referee, so two identical requests arriving together still create
-- one transfer. Rows created before this migration keep NULLs, which the index allows.
ALTER TABLE transfers
    ADD COLUMN owner_sub       TEXT,
    ADD COLUMN idempotency_key TEXT,
    ADD COLUMN request_hash    TEXT;

CREATE UNIQUE INDEX transfers_idempotency_idx ON transfers (owner_sub, idempotency_key);
