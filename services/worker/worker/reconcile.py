"""Daily reconciliation (F10, SR-13). Run with: python -m worker.reconcile

1. Lists transfers stuck in PENDING for longer than STUCK_AFTER_MINUTES.
2. For every account, checks opening balance + completed money in - completed money
   out = current balance, and that the total across all accounts has not changed.

Exits 0 when everything reconciles and 1 when anything needs a person to look at it,
so a scheduler or pipeline can alert on the exit code.
"""
import os
import sys

import psycopg

from .config import settings

STUCK_AFTER_MINUTES = int(os.getenv("STUCK_AFTER_MINUTES", "10"))


def reconcile(conn: psycopg.Connection) -> list[str]:
    problems = []
    stuck = conn.execute(
        "SELECT id, from_account, amount_pence, created_at FROM transfers "
        "WHERE status = 'PENDING' AND created_at < now() - make_interval(mins => %s) "
        "ORDER BY created_at",
        (STUCK_AFTER_MINUTES,),
    ).fetchall()
    for tid, src, amount, created in stuck:
        problems.append(f"stuck PENDING since {created:%d/%m/%Y %H:%M}: {tid} ({src}, {amount} pence)")

    rows = conn.execute(
        """
        SELECT a.id, a.opening_balance_pence, a.balance_pence,
               COALESCE((SELECT sum(amount_pence) FROM transfers
                         WHERE to_account = a.id AND status = 'COMPLETED'), 0) AS money_in,
               COALESCE((SELECT sum(amount_pence) FROM transfers
                         WHERE from_account = a.id AND status = 'COMPLETED'), 0) AS money_out
        FROM accounts a ORDER BY a.id
        """
    ).fetchall()
    opening_total = current_total = 0
    for account, opening, balance, money_in, money_out in rows:
        expected = opening + money_in - money_out
        opening_total += opening
        current_total += balance
        if balance != expected:
            problems.append(
                f"{account}: balance {balance} pence, but opening {opening} + in {money_in} "
                f"- out {money_out} = {expected} (difference {balance - expected})"
            )
    if opening_total != current_total:
        problems.append(f"total across accounts changed: {opening_total} -> {current_total} pence")
    print(f"accounts checked: {len(rows)}; total {current_total} pence "
          f"(opening {opening_total}); stuck transfers: {len(stuck)}")
    return problems


def main() -> int:
    with psycopg.connect(settings.database_url, password=settings.database_password()) as conn:
        problems = reconcile(conn)
    if problems:
        print("RECONCILIATION FAILED")
        for p in problems:
            print(" -", p)
        return 1
    print("RECONCILED: every balance is explained by its transfers")
    return 0


if __name__ == "__main__":
    sys.exit(main())
