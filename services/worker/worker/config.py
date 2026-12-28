"""Runtime configuration, read from environment variables."""
import os
import socket
from dataclasses import dataclass
from pathlib import Path
from urllib.parse import urlsplit


def _flag(name: str, default: str = "false") -> bool:
    return os.getenv(name, default).strip().lower() in {"1", "true", "yes", "on"}


@dataclass(frozen=True)
class Settings:
    # F06: no password in code, in the repository or in environment variables. The URL
    # carries no password; it is read from a file that Compose mounts under /run/secrets.
    database_url: str = os.getenv("DATABASE_URL", "postgresql://sterlingline_worker@postgres:5432/sterlingline")
    database_password_file: str = os.getenv("DATABASE_PASSWORD_FILE", "/run/secrets/worker_db_password")
    redis_url: str = os.getenv("REDIS_URL", "redis://redis:6379/0")
    # AB#27: a Redis ACL user of its own, allowed only the commands this service runs.
    redis_username: str = os.getenv("REDIS_USERNAME", "worker")
    redis_password_file: str = os.getenv("REDIS_PASSWORD_FILE", "/run/secrets/redis_worker_password")
    # F10: transfers arrive on a Redis stream and are read through a consumer group.
    transfer_stream: str = os.getenv("TRANSFER_STREAM", "transfers.stream")
    consumer_group: str = os.getenv("TRANSFER_CONSUMER_GROUP", "transfer-workers")
    # Consumer name inside the group: the container hostname, unique per worker.
    worker_name: str = os.getenv("WORKER_NAME", socket.gethostname())
    dead_letter_stream: str = os.getenv("DEAD_LETTER_STREAM", "transfers.dead")
    # A message unacknowledged this long is reclaimed by another worker (crash recovery).
    reclaim_idle_ms: int = int(os.getenv("RECLAIM_IDLE_MS", "60000"))
    # After this many deliveries a message is moved to the dead-letter stream.
    max_deliveries: int = int(os.getenv("MAX_DELIVERIES", "5"))
    # CR-07: PENDING transfers older than this are re-queued, in case the API saved the
    # transfer but could not reach Redis. Checked every sweep_interval_s seconds.
    sweep_after_s: int = int(os.getenv("SWEEP_AFTER_S", "120"))
    sweep_interval_s: int = int(os.getenv("SWEEP_INTERVAL_S", "60"))
    # Lab-only fault injection for the F10 crash test: pause this many seconds inside the
    # settlement transaction, before it commits, so the worker can be killed mid-transfer.
    # Always 0 outside a test.
    chaos_pause_before_commit_s: float = float(os.getenv("CHAOS_PAUSE_BEFORE_COMMIT_S", "0"))
    fraud_rule_v2_enabled: bool = _flag("FRAUD_RULE_V2_ENABLED")
    health_port: int = int(os.getenv("HEALTH_PORT", "8081"))
    log_level: str = os.getenv("LOG_LEVEL", "INFO")

    def __post_init__(self) -> None:
        if urlsplit(self.database_url).password:
            raise RuntimeError(
                "DATABASE_URL must not contain a password (F06); set DATABASE_PASSWORD_FILE instead"
            )
        if urlsplit(self.redis_url).password:
            raise RuntimeError("REDIS_URL must not contain a password; set REDIS_PASSWORD_FILE instead")

    def redis_password(self) -> str:
        try:
            return Path(self.redis_password_file).read_text().strip()
        except OSError as exc:
            raise RuntimeError(
                f"cannot read the Redis password file {self.redis_password_file}"
            ) from exc

    def database_password(self) -> str:
        # Read for every new connection, so a rotated password is picked up without a rebuild.
        try:
            return Path(self.database_password_file).read_text().strip()
        except OSError as exc:
            raise RuntimeError(
                f"cannot read the database password file {self.database_password_file}"
            ) from exc


settings = Settings()
