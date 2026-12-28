"""F06: the database password never comes from code or a URL."""
import pytest

from worker.config import Settings


def test_refuses_a_password_inside_the_database_url():
    with pytest.raises(RuntimeError, match="must not contain a password"):
        Settings(database_url="postgresql://sterlingline:sterlingline@postgres:5432/sterlingline")


def test_reads_the_password_from_the_secret_file(tmp_path):
    secret = tmp_path / "postgres_password"
    secret.write_text("rotated-value\n")
    assert Settings(database_password_file=str(secret)).database_password() == "rotated-value"


def test_missing_secret_file_fails_without_revealing_a_value(tmp_path):
    with pytest.raises(RuntimeError, match="cannot read the database password file"):
        Settings(database_password_file=str(tmp_path / "missing")).database_password()


def test_refuses_a_password_inside_the_redis_url():
    with pytest.raises(RuntimeError, match="REDIS_URL must not contain a password"):
        # Built from parts so the test file itself never holds a credential-shaped URL.
        Settings(redis_url="redis://api:" + "not-a-real-password" + "@redis:6379/0")


def test_reads_the_redis_password_from_the_secret_file(tmp_path):
    secret = tmp_path / "redis_password"
    secret.write_text("acl-user-secret\n")
    assert Settings(redis_password_file=str(secret)).redis_password() == "acl-user-secret"
