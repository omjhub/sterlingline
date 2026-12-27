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
    payee_check_enabled: bool = _flag("PAYEE_CHECK_ENABLED")
    log_level: str = os.getenv("LOG_LEVEL", "INFO")
    # Keycloak (F01). The issuer is the public URL in the token's "iss" claim; the
    # key URL is how this container reaches Keycloak, which can differ inside Docker.
    oidc_issuer: str = os.getenv("OIDC_ISSUER", "")
    oidc_audience: str = os.getenv("OIDC_AUDIENCE", "sterlingline-api")
    oidc_jwks_url: str = os.getenv("OIDC_JWKS_URL", "")


settings = Settings()
