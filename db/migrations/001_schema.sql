-- SterlingLine core schema. Amounts are stored in pence (100 pence = 1 GBP).
CREATE TABLE accounts (
    id            TEXT PRIMARY KEY,
    owner         TEXT NOT NULL,
    balance_pence BIGINT NOT NULL CHECK (balance_pence >= 0)
);

CREATE TABLE transfers (
    id           UUID PRIMARY KEY,
    from_account TEXT NOT NULL,
    to_account   TEXT NOT NULL,
    amount_pence BIGINT NOT NULL CHECK (amount_pence > 0),
    reference    TEXT DEFAULT '',
    status       TEXT NOT NULL,
    reason       TEXT,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX transfers_created_at_idx ON transfers (created_at DESC);
