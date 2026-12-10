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
