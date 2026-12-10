# Changelog

## 1.0.0

- Payments API (`/api/v1`) for accounts and transfers.
- Transfer worker with single-transfer limit and v2 pattern rule (behind `FRAUD_RULE_V2_ENABLED`).
- Worker health endpoints on port 8081.
- Confirmation of Payee check (behind `PAYEE_CHECK_ENABLED`, stub provider).
- Merchant dashboard with GBP formatting.
- PostgreSQL migrations and synthetic development data.
- Payday peak k6 load test.
