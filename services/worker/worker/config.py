"""Runtime configuration, read from environment variables."""
import os
from dataclasses import dataclass


def _flag(name: str, default: str = "false") -> bool:
    return os.getenv(name, default).strip().lower() in {"1", "true", "yes", "on"}


@dataclass(frozen=True)
class Settings:
    database_url: str = os.getenv(
        "DATABASE_URL", "postgresql://sterlingline:sterlingline@postgres:5432/sterlingline"
    )
    redis_url: str = os.getenv("REDIS_URL", "redis://redis:6379/0")
    transfer_queue: str = os.getenv("TRANSFER_QUEUE", "transfers")
    fraud_rule_v2_enabled: bool = _flag("FRAUD_RULE_V2_ENABLED")
    health_port: int = int(os.getenv("HEALTH_PORT", "8081"))
    log_level: str = os.getenv("LOG_LEVEL", "INFO")


settings = Settings()
