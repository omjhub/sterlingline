from worker.fraud import SINGLE_TRANSFER_LIMIT_PENCE, fraud_check


def test_allows_normal_amount():
    assert fraud_check(150_000) is None


def test_allows_amount_at_limit():
    assert fraud_check(SINGLE_TRANSFER_LIMIT_PENCE) is None


def test_blocks_amount_above_limit():
    assert fraud_check(SINGLE_TRANSFER_LIMIT_PENCE + 1) == "amount above single-transfer limit"


def test_pattern_rule_off_by_default():
    assert fraud_check(800) is None


def test_pattern_rule_flags_pattern_when_enabled():
    assert fraud_check(800, pattern_rule_enabled=True) == "suspicious amount pattern"


# AB#20 velocity: the guide's test case, 11 transfers of GBP 24,000 within an hour.
from worker.fraud import velocity_check  # noqa: E402

GBP_24K = 2_400_000


def test_tenth_transfer_of_24k_in_an_hour_is_allowed():
    assert velocity_check(GBP_24K, {"1 hour": (9, 9 * GBP_24K), "24 hours": (9, 9 * GBP_24K)}) is None


def test_eleventh_transfer_of_24k_in_an_hour_is_blocked():
    reason = velocity_check(GBP_24K, {"1 hour": (10, 10 * GBP_24K), "24 hours": (10, 10 * GBP_24K)})
    assert reason == "velocity: more than GBP 250,000 in 1 hour"


def test_too_many_transfers_in_an_hour_are_blocked_even_when_small():
    assert velocity_check(100, {"1 hour": (200, 20_000)}) == "velocity: more than 200 transfers in 1 hour"


def test_daily_total_is_enforced_across_hours():
    history = {"1 hour": (0, 0), "24 hours": (50, 99_000_000)}
    assert velocity_check(2_000_000, history) == "velocity: more than GBP 1,000,000 in 24 hours"


def test_first_transfer_of_the_day_passes():
    assert velocity_check(GBP_24K, {}) is None
