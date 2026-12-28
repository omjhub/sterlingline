-- F10 / SR-13: reconciliation. Every account keeps the balance it started with, so a
-- job can prove that opening balance + money in - money out = balance now, for every
-- account. Any difference means money was created or lost and is reported.
ALTER TABLE accounts ADD COLUMN opening_balance_pence BIGINT;

-- Works on a fresh database and on one that already has completed transfers: work
-- the opening balance back from today's balance and the completed history.
UPDATE accounts a SET opening_balance_pence = a.balance_pence
    + COALESCE((SELECT sum(t.amount_pence) FROM transfers t
                WHERE t.from_account = a.id AND t.status = 'COMPLETED'), 0)
    - COALESCE((SELECT sum(t.amount_pence) FROM transfers t
                WHERE t.to_account = a.id AND t.status = 'COMPLETED'), 0);

ALTER TABLE accounts ALTER COLUMN opening_balance_pence SET NOT NULL;

-- The worker's sweep looks for PENDING transfers by age.
CREATE INDEX transfers_pending_idx ON transfers (created_at) WHERE status = 'PENDING';
