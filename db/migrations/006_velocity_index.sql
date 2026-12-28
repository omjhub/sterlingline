-- AB#20 / T27 / SR-27: the velocity check reads each account's completed transfers
-- over the last 24 hours on every payment, so it needs an index to stay fast.
CREATE INDEX transfers_velocity_idx ON transfers (from_account, created_at)
    WHERE status = 'COMPLETED';
