"""Token verification and caller identity (F01, SR-01, SR-09).

Every /api/v1 route depends on require_caller. It accepts only a Keycloak access
token that is signed by the realm's published key, issued by our realm, meant for
this API, and not expired. The caller's accounts come from the token's "accounts"
claim, which Keycloak sets from the realm file; callers cannot change it.
"""
import logging
from dataclasses import dataclass

import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from .config import settings

log = logging.getLogger("sterlingline.auth")

# Fail closed: without an issuer and key URL no token can be checked properly,
# and PyJWT skips the issuer check when the expected issuer is empty.
if not settings.oidc_issuer or not settings.oidc_jwks_url or not settings.oidc_audience:
    raise RuntimeError("OIDC_ISSUER, OIDC_AUDIENCE and OIDC_JWKS_URL must be set")

# Only the algorithm Keycloak signs with. Never take the algorithm from the token.
ALGORITHMS = ["RS256"]

# Fetches Keycloak's public keys and caches them; a new key ID triggers a refetch.
jwks_client = jwt.PyJWKClient(settings.oidc_jwks_url, cache_keys=True, lifespan=300, timeout=5)

bearer = HTTPBearer(auto_error=False)


@dataclass(frozen=True)
class Caller:
    subject: str
    client_id: str
    accounts: frozenset[str]

    def owns(self, account_id: str) -> bool:
        return account_id in self.accounts


def _unauthorised() -> HTTPException:
    # One message for every failure, so the response does not help an attacker.
    return HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="invalid or missing access token",
        headers={"WWW-Authenticate": "Bearer"},
    )


def require_caller(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
) -> Caller:
    if credentials is None:
        raise _unauthorised()
    token = credentials.credentials
    try:
        signing_key = jwks_client.get_signing_key_from_jwt(token).key
        claims = jwt.decode(
            token,
            signing_key,
            algorithms=ALGORITHMS,
            audience=settings.oidc_audience,
            issuer=settings.oidc_issuer,
            leeway=30,
            options={"require": ["exp", "iat", "iss", "aud", "sub"]},
        )
    except jwt.PyJWKClientConnectionError:
        log.error("cannot reach the identity provider's key endpoint")
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, "authentication unavailable")
    except (jwt.PyJWKClientError, jwt.InvalidTokenError) as exc:
        log.info("rejected token: %s", type(exc).__name__)
        raise _unauthorised()

    # Keycloak marks access tokens "Bearer"; refuse ID and other token types.
    if claims.get("typ") != "Bearer":
        log.info("rejected token: wrong typ")
        raise _unauthorised()

    accounts = claims.get("accounts", [])
    if isinstance(accounts, str):
        accounts = [accounts]
    if not isinstance(accounts, list) or not all(isinstance(a, str) for a in accounts):
        log.info("rejected token: malformed accounts claim")
        raise _unauthorised()

    return Caller(
        subject=claims["sub"],
        client_id=str(claims.get("azp", "")),
        accounts=frozenset(accounts),
    )
