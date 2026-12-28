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


# AB#20 / T27 / AC-12 / SR-27: limits per sending account over rolling windows, so a
# large payment split into many smaller ones is still caught. Only COMPLETED transfers
# count, and the check runs while the sending account is locked, so two workers cannot
# both slip a transfer under the limit at the same moment.
VELOCITY_LIMITS = (
    # (window, maximum transfers, maximum total in pence)
    ("1 hour", 200, 25_000_000),  # GBP 250,000 an hour
    ("24 hours", 1_000, 100_000_000),  # GBP 1,000,000 a day
)


def velocity_check(amount_pence: int, history: dict[str, tuple[int, int]]) -> str | None:
    """history maps each window to (count, total pence) already sent; None means pass."""
    for window, max_count, max_total in VELOCITY_LIMITS:
        count, total = history.get(window, (0, 0))
        if count + 1 > max_count:
            return f"velocity: more than {max_count} transfers in {window}"
        if total + amount_pence > max_total:
            return f"velocity: more than GBP {max_total // 100:,} in {window}"
    return None
