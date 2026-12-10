"""Fraud rules applied to every transfer before money moves."""

# Internal single-transfer limit, below the 1,000,000 GBP Faster Payments scheme limit.
SINGLE_TRANSFER_LIMIT_PENCE = 25_000_000  # 250,000 GBP


def fraud_check(amount_pence: int, pattern_rule_enabled: bool = False) -> str | None:
    """Return a block reason, or None if the transfer passes."""
    if amount_pence > SINGLE_TRANSFER_LIMIT_PENCE:
        return "amount above single-transfer limit"
    if pattern_rule_enabled and amount_pence % 8 == 0:
        # Rule v2: flags amounts that match a structuring pattern seen in
        # recent fraud cases. Off by default until the fraud team signs it off.
        return "suspicious amount pattern"
    return None
