#!/bin/bash
# AB#27 / SR-31 / T18: one database role per service, each allowed only what its code
# runs. The superuser (POSTGRES_USER) owns the tables and is for migrations only; the
# applications never log in as it. If the API is compromised, the attacker cannot
# update balances, delete transfers or drop tables.
#
# Postgres runs this once, when it initialises an empty data volume. Passwords are
# read from the secret files inside psql (\set with backticks), so they never appear
# in a command line or in this file.
set -euo pipefail

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<'SQL'
\set api_pw `cat /run/secrets/api_db_password`
\set worker_pw `cat /run/secrets/worker_db_password`

CREATE ROLE sterlingline_api    LOGIN PASSWORD :'api_pw'    CONNECTION LIMIT 20;
CREATE ROLE sterlingline_worker LOGIN PASSWORD :'worker_pw' CONNECTION LIMIT 10;

-- Nobody gets anything by default: no connecting, no temporary tables, no schema use.
REVOKE ALL ON DATABASE :"DBNAME" FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT CONNECT ON DATABASE :"DBNAME" TO sterlingline_api, sterlingline_worker;
GRANT USAGE ON SCHEMA public TO sterlingline_api, sterlingline_worker;

-- API: read accounts; create and read transfers. No UPDATE, no DELETE.
GRANT SELECT         ON accounts  TO sterlingline_api;
GRANT SELECT, INSERT ON transfers TO sterlingline_api;

-- Worker: read and lock rows; change only balances and transfer outcomes.
-- No INSERT, no DELETE, and no UPDATE of amounts, account IDs or owners.
GRANT SELECT                        ON accounts  TO sterlingline_worker;
GRANT UPDATE (balance_pence)        ON accounts  TO sterlingline_worker;
GRANT SELECT                        ON transfers TO sterlingline_worker;
GRANT UPDATE (status, reason)       ON transfers TO sterlingline_worker;
SQL
echo "004_app_roles: created sterlingline_api and sterlingline_worker"
