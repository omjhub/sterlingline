# Runbook: production release

Owner: on-call engineer. Typical duration: 2 hours.

## Before you start

- Agree the release window in the #releases channel.
- Make sure you have SSH access to `app-01` and `app-02` and the production `.env` file from the shared drive.

## Steps

1. SSH to each application server:
   ```bash
   ssh deploy@app-01.prod.sterlingline.internal
   ```
2. Pull the latest code:
   ```bash
   cd /opt/sterlingline && git pull origin main
   ```
3. Copy the production `.env` into place if it has changed.
4. Rebuild and restart the services:
   ```bash
   docker compose up --build -d api worker web
   ```
5. Check the dashboard loads and send a small test transfer.
6. Repeat on `app-02`.
7. Post "release done" in #releases.

## If something goes wrong

Check out the previous commit on each server and run step 4 again. Ask in #engineering if you are unsure which commit was live before.
