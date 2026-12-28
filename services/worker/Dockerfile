FROM python:3.12
WORKDIR /app
# F04: every package must match the SHA-256 in the lockfile export, or the build fails.
COPY requirements.txt .
RUN pip install --no-cache-dir --require-hashes -r requirements.txt
COPY . .
EXPOSE 8081
CMD ["python", "-m", "worker.main"]
