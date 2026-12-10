"""Confirmation of Payee (CoP) client.

SterlingLine checks the payee name against the receiving account before a
transfer is accepted. Until the provider integration is signed off, this
module calls a local stub that reproduces the provider's typical response
times (0.5 to 2 seconds). The check is off by default and switched on with
PAYEE_CHECK_ENABLED=true.
"""
import logging
import random
import time

log = logging.getLogger(__name__)


def confirm_payee(account_id: str) -> str:
    """Return the CoP match result for an account. The stub always matches."""
    started = time.perf_counter()
    time.sleep(random.uniform(0.5, 2.0))  # provider round trip
    log.debug("payee check for %s took %.2fs", account_id, time.perf_counter() - started)
    return "MATCH"
