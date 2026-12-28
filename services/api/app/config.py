"""Runtime configuration, read from environment variables."""
import os
from dataclasses import dataclass
from pathlib import Path
from urllib.parse import urlsplit


def _flag(name: str, default: str = "false") -> bool:
    return os.getenv(name, default).strip().lower() in {"1", "true", "yes", "on"}


@dataclass(frozen=True)
class Settings:
    # F06: no password in code, in the repository or in environment variables. The URL
    # carries no password; it is read from a file that Compose mounts under /run/secrets.
    database_url: str = os.getenv("DATABASE_URL", "postgresql://sterlingline_api@postgres:5432/sterlingline")
    database_password_file: str = os.getenv("DATABASE_PASSWORD_FILE", "/run/secrets/api_db_password")
    redis_url: str = os.getenv("REDIS_URL", "redis://redis:6379/0")
    # AB#27: a Redis ACL user of its own, allowed only the commands this service runs.
    redis_username: str = os.getenv("REDIS_USERNAME", "api")
    redis_password_file: str = os.getenv("REDIS_PASSWORD_FILE", "/run/secrets/redis_api_password")
    transfer_stream: str = os.getenv("TRANSFER_STREAM", "transfers.stream")  # F10
    # CR-20: the API answers only for these Host names; anything else gets 400.
    allowed_hosts: str = os.getenv("ALLOWED_HOSTS", "localhost,sterlingline.local")
    payee_check_enabled: bool = _flag("PAYEE_CHECK_ENABLED")
    log_level: str = os.getenv("LOG_LEVEL", "INFO")
    # Keycloak (F01). The issuer is the public URL in the token's "iss" claim; the
    # key URL is how this container reaches Keycloak, which can differ inside Docker.
    oidc_issuer: str = os.getenv("OIDC_ISSUER", "")
    oidc_audience: str = os.getenv("OIDC_AUDIENCE", "sterlingline-api")
    oidc_jwks_url: str = os.getenv("OIDC_JWKS_URL", "")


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
