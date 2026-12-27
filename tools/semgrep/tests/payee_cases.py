def confirm_payee(account_id): ...


def bad(t):
    # ruleid: sterlingline-payee-check-result-ignored
    confirm_payee(t.to_account)


def good(t):
    # ok: sterlingline-payee-check-result-ignored
    result = confirm_payee(t.to_account)
    if result != "MATCH":
        raise ValueError("payee does not match")


def good_inline(t):
    # ok: sterlingline-payee-check-result-ignored
    if confirm_payee(t.to_account) != "MATCH":
        raise ValueError("payee does not match")
