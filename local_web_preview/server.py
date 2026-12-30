#!/usr/bin/env python3
"""Smart Spend AI — Local SQLite Backend & Web Preview Server.

Uses only Python standard library modules (http.server, sqlite3, json, datetime)
so it runs offline with zero extra installs. Implements the exact SRS §8 schema,
integer-paise arithmetic (BR-01..BR-07), and Smart Advisor rules (SA-01..SA-07).
"""

from __future__ import annotations

import calendar
import datetime as dt
import json
import os
import sqlite3
import sys
import urllib.parse
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any

BASE_DIR = Path(__file__).resolve().parent
DB_PATH = BASE_DIR / "smart_spend_ai.db"
HOST = "127.0.0.1"
PORT = int(os.environ.get("PORT", "8080"))

MAX_AMOUNT_PAISE = 1_000_000_000  # ₹1,00,00,000.00
MAX_NOTE_LENGTH = 100
MAX_CATEGORY_NAME_LENGTH = 30

DEFAULT_EXPENSE_CATEGORIES = [
    ("Food", "🍽️", "#0F766E"),
    ("Travel", "🚌", "#2563EB"),
    ("Education", "🎓", "#7C3AED"),
    ("Stationery", "📝", "#D97706"),
    ("Rent", "🏠", "#475569"),
    ("Recharge", "📱", "#0891B2"),
    ("Shopping", "🛍️", "#DB2777"),
    ("Entertainment", "🎬", "#9333EA"),
    ("Health", "🩺", "#DC2626"),
    ("Other", "📦", "#64748B"),
]

DEFAULT_INCOME_CATEGORIES = [
    ("Allowance", "👛", "#15803D"),
    ("Scholarship", "🏅", "#0F766E"),
    ("Part-time job", "💼", "#2563EB"),
    ("Gift", "🎁", "#DB2777"),
    ("Other", "💰", "#64748B"),
]


def today_str() -> str:
    return dt.date.today().isoformat()


def current_month_key() -> str:
    return dt.date.today().strftime("%Y-%m")


def now_iso() -> str:
    return dt.datetime.now().isoformat(timespec="seconds")


def prev_month_key(month_key: str) -> str:
    y, m = map(int, month_key.split("-"))
    if m == 1:
        return f"{y - 1:04d}-12"
    return f"{y:04d}-{m - 1:02d}"


def month_bounds(month_key: str) -> tuple[str, str, int]:
    y, m = map(int, month_key.split("-"))
    days = calendar.monthrange(y, m)[1]
    return f"{y:04d}-{m:02d}-01", f"{y:04d}-{m:02d}-{days:02d}", days


def get_conn() -> sqlite3.Connection:
    conn = sqlite3.connect(str(DB_PATH))
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    return conn


def seed_default_categories(conn: sqlite3.Connection) -> None:
    cur = conn.execute("SELECT COUNT(*) FROM categories")
    if cur.fetchone()[0] > 0:
        return
    for name, icon, color in DEFAULT_EXPENSE_CATEGORIES:
        conn.execute(
            "INSERT INTO categories (name, type, icon, color, is_default) VALUES (?, 'expense', ?, ?, 1)",
            (name, icon, color),
        )
    for name, icon, color in DEFAULT_INCOME_CATEGORIES:
        conn.execute(
            "INSERT INTO categories (name, type, icon, color, is_default) VALUES (?, 'income', ?, ?, 1)",
            (name, icon, color),
        )


def init_db() -> None:
    with get_conn() as conn:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS categories (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 30),
                type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
                icon TEXT NOT NULL,
                color TEXT NOT NULL,
                is_default INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1))
            )
            """
        )
        conn.execute(
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_categories_name_type ON categories (lower(trim(name)), type)"
        )
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS transactions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
                amount_paise INTEGER NOT NULL CHECK (amount_paise > 0),
                category_id INTEGER NOT NULL,
                date TEXT NOT NULL,
                note TEXT NOT NULL DEFAULT '' CHECK (length(note) <= 100),
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE RESTRICT
            )
            """
        )
        conn.execute(
            "CREATE INDEX IF NOT EXISTS idx_transactions_date ON transactions (date)"
        )
        conn.execute(
            "CREATE INDEX IF NOT EXISTS idx_transactions_category ON transactions (category_id)"
        )
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS budgets (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                month TEXT NOT NULL,
                category_id INTEGER,
                limit_paise INTEGER NOT NULL CHECK (limit_paise > 0),
                FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE RESTRICT
            )
            """
        )
        conn.execute(
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_budgets_overall_month ON budgets (month) WHERE category_id IS NULL"
        )
        conn.execute(
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_budgets_category_month ON budgets (month, category_id) WHERE category_id IS NOT NULL"
        )
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS alerts (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                month TEXT NOT NULL,
                category_id INTEGER,
                level INTEGER NOT NULL CHECK (level IN (80, 100)),
                message TEXT NOT NULL,
                is_read INTEGER NOT NULL DEFAULT 0 CHECK (is_read IN (0, 1)),
                created_at TEXT NOT NULL,
                FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE RESTRICT
            )
            """
        )
        conn.execute(
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_alerts_overall_once ON alerts (month, level) WHERE category_id IS NULL"
        )
        conn.execute(
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_alerts_category_once ON alerts (month, category_id, level) WHERE category_id IS NOT NULL"
        )
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            )
            """
        )
        conn.execute(
            "INSERT OR IGNORE INTO settings (key, value) VALUES ('theme_mode', 'light')"
        )
        conn.execute(
            "INSERT OR IGNORE INTO settings (key, value) VALUES ('notifications_enabled', 'true')"
        )
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS chat_messages (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                sender TEXT NOT NULL CHECK (sender IN ('user', 'assistant')),
                message TEXT NOT NULL CHECK (length(trim(message)) > 0),
                created_at TEXT NOT NULL
            )
            """
        )
        seed_default_categories(conn)
        conn.commit()


def format_inr(paise: int) -> str:
    sign = "-" if paise < 0 else ""
    abs_p = abs(paise)
    rupees = abs_p // 100
    rem = abs_p % 100
    s = str(rupees)
    if len(s) > 3:
        last3 = s[-3:]
        rest = s[:-3]
        parts = []
        while len(rest) > 2:
            parts.insert(0, rest[-2:])
            rest = rest[:-2]
        if rest:
            parts.insert(0, rest)
        s = ",".join(parts) + "," + last3
    if rem == 0:
        return f"{sign}₹{s}"
    return f"{sign}₹{s}.{rem:02d}"


def parse_amount_to_paise(raw: Any) -> int:
    if raw is None:
        raise ValueError("Enter an amount")
    text = str(raw).strip().replace(",", "").replace("₹", "")
    if not text:
        raise ValueError("Enter an amount")
    if text.startswith("-"):
        raise ValueError("Enter a valid amount")
    parts = text.split(".")
    if len(parts) > 2:
        raise ValueError("Enter a valid amount")
    whole = parts[0] if parts[0] else "0"
    frac = parts[1] if len(parts) == 2 else ""
    if not whole.isdigit() or (frac and not frac.isdigit()):
        raise ValueError("Enter a valid amount")
    if len(frac) > 2:
        raise ValueError("Enter a valid amount (at most 2 decimals)")
    frac = frac.ljust(2, "0")
    paise = int(whole) * 100 + int(frac)
    if paise <= 0:
        raise ValueError("Enter a valid amount")
    if paise > MAX_AMOUNT_PAISE:
        raise ValueError("Amount is too large")
    return paise


def validate_date(raw: Any) -> str:
    if not raw or not str(raw).strip():
        raise ValueError("Choose a date")
    text = str(raw).strip()
    try:
        parsed = dt.date.fromisoformat(text)
    except ValueError as exc:
        raise ValueError("Enter a valid date (YYYY-MM-DD)") from exc
    if parsed > dt.date.today():
        raise ValueError("Date cannot be in the future")
    return parsed.isoformat()


def check_and_sync_budget_alerts(conn: sqlite3.Connection, month_key: str) -> list[dict[str, Any]]:
    start, end, _ = month_bounds(month_key)
    notif_row = conn.execute(
        "SELECT value FROM settings WHERE key = 'notifications_enabled'"
    ).fetchone()
    notif_enabled = (notif_row["value"] if notif_row else "true") == "true"

    new_alerts: list[dict[str, Any]] = []
    budgets = conn.execute(
        """
        SELECT b.id, b.month, b.category_id, b.limit_paise, c.name AS category_name
        FROM budgets b
        LEFT JOIN categories c ON c.id = b.category_id
        WHERE b.month = ?
        """,
        (month_key,),
    ).fetchall()

    for b in budgets:
        cat_id = b["category_id"]
        limit_paise = int(b["limit_paise"])
        if cat_id is None:
            spent = int(
                conn.execute(
                    "SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'expense' AND date BETWEEN ? AND ?",
                    (start, end),
                ).fetchone()[0]
            )
            label = "Monthly overall budget"
        else:
            spent = int(
                conn.execute(
                    "SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'expense' AND category_id = ? AND date BETWEEN ? AND ?",
                    (cat_id, start, end),
                ).fetchone()[0]
            )
            label = f"{b['category_name']} budget"

        pct = (spent * 100.0 / limit_paise) if limit_paise > 0 else 0.0

        # Clear stale alerts if spending dropped below threshold after edit/delete.
        if cat_id is None:
            if pct < 80:
                conn.execute("DELETE FROM alerts WHERE month = ? AND category_id IS NULL", (month_key,))
            elif pct < 100:
                conn.execute("DELETE FROM alerts WHERE month = ? AND category_id IS NULL AND level = 100", (month_key,))
        else:
            if pct < 80:
                conn.execute("DELETE FROM alerts WHERE month = ? AND category_id = ?", (month_key, cat_id))
            elif pct < 100:
                conn.execute("DELETE FROM alerts WHERE month = ? AND category_id = ? AND level = 100", (month_key, cat_id))

        if not notif_enabled:
            continue

        levels_to_trigger = []
        if pct >= 100:
            levels_to_trigger = [100]
        elif pct >= 80:
            levels_to_trigger = [80]

        for lvl in levels_to_trigger:
            if cat_id is None:
                exists = conn.execute(
                    "SELECT 1 FROM alerts WHERE month = ? AND category_id IS NULL AND level = ?",
                    (month_key, lvl),
                ).fetchone()
            else:
                exists = conn.execute(
                    "SELECT 1 FROM alerts WHERE month = ? AND category_id = ? AND level = ?",
                    (month_key, cat_id, lvl),
                ).fetchone()
            if exists:
                continue
            if lvl == 100:
                msg = f"{label} reached 100% ({format_inr(spent)} of {format_inr(limit_paise)})."
            else:
                msg = f"{label} is at {pct:.0f}% ({format_inr(spent)} of {format_inr(limit_paise)})."
            cur = conn.execute(
                "INSERT INTO alerts (month, category_id, level, message, is_read, created_at) VALUES (?, ?, ?, ?, 0, ?)",
                (month_key, cat_id, lvl, msg, now_iso()),
            )
            new_alerts.append(
                {
                    "id": cur.lastrowid,
                    "month": month_key,
                    "category_id": cat_id,
                    "level": lvl,
                    "message": msg,
                }
            )

    return new_alerts


def evaluate_advisor(conn: sqlite3.Connection, month_key: str) -> dict[str, Any]:
    start, end, days_in_month = month_bounds(month_key)
    today = dt.date.today()
    is_current_month = month_key == today.strftime("%Y-%m")
    if is_current_month:
        day_of_month = today.day
        days_left = max(1, days_in_month - today.day + 1)
    else:
        day_of_month = days_in_month
        days_left = 1

    monthly_income = int(
        conn.execute(
            "SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'income' AND date BETWEEN ? AND ?",
            (start, end),
        ).fetchone()[0]
    )
    monthly_expense = int(
        conn.execute(
            "SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'expense' AND date BETWEEN ? AND ?",
            (start, end),
        ).fetchone()[0]
    )
    expense_count = int(
        conn.execute(
            "SELECT COUNT(*) FROM transactions WHERE type = 'expense' AND date BETWEEN ? AND ?",
            (start, end),
        ).fetchone()[0]
    )
    overall_budget_row = conn.execute(
        "SELECT limit_paise FROM budgets WHERE month = ? AND category_id IS NULL",
        (month_key,),
    ).fetchone()
    budget_paise = int(overall_budget_row["limit_paise"]) if overall_budget_row else 0

    tips: list[dict[str, Any]] = []
    sa01_triggered = False

    if budget_paise <= 0:
        tips.append(
            {
                "rule_id": "BUDGET",
                "priority": 3,
                "severity": "info",
                "title": "Set a monthly budget",
                "message": "No overall budget is set for this month yet. Setting a monthly limit unlocks overspending alerts and safe daily spend guidance.",
                "metric": "No limit set",
            }
        )
    else:
        used_pct = (monthly_expense * 100.0) / budget_paise
        remaining_paise = budget_paise - monthly_expense
        safe_daily = (remaining_paise // days_left) if remaining_paise > 0 else 0

        # SA-01: >= 100%
        if used_pct >= 100.0:
            sa01_triggered = True
            over = monthly_expense - budget_paise
            tips.append(
                {
                    "rule_id": "SA-01",
                    "priority": 1,
                    "severity": "danger",
                    "title": "Monthly budget exceeded",
                    "message": f"You have used {used_pct:.1f}% of your {format_inr(budget_paise)} budget ({format_inr(over)} overspent). Limit spending to essentials for the remaining days.",
                    "metric": f"{format_inr(over)} over limit",
                }
            )
        # SA-02: 80% to < 100%
        elif used_pct >= 80.0:
            tips.append(
                {
                    "rule_id": "SA-02",
                    "priority": 2,
                    "severity": "warning",
                    "title": "Near monthly budget limit",
                    "message": f"You have used {used_pct:.1f}% of your {format_inr(budget_paise)} budget. {format_inr(remaining_paise)} remains for {days_left} day(s) — safe daily spend is {format_inr(safe_daily)}.",
                    "metric": f"{format_inr(safe_daily)}/day safe",
                }
            )

        # SA-03: share of budget used exceeds share of month passed by > 10 points
        if not sa01_triggered:
            month_passed_pct = (day_of_month * 100.0) / days_in_month
            if used_pct - month_passed_pct > 10.0:
                tips.append(
                    {
                        "rule_id": "SA-03",
                        "priority": 3,
                        "severity": "warning",
                        "title": "Spending ahead of pace",
                        "message": f"You used {used_pct:.1f}% of your budget while only {month_passed_pct:.1f}% of the month has passed. Keep spending around {format_inr(safe_daily)}/day over the next {days_left} day(s).",
                        "metric": f"+{used_pct - month_passed_pct:.1f} pts ahead",
                    }
                )

    enough_pattern_data = expense_count >= 7

    if enough_pattern_data:
        # SA-04: Category > 20% above same days of last month
        p_month = prev_month_key(month_key)
        p_start, _, p_days = month_bounds(p_month)
        p_end_day = min(day_of_month, p_days)
        p_end = f"{p_month}-{p_end_day:02d}"
        c_end = f"{month_key}-{min(day_of_month, days_in_month):02d}"

        cur_cats = {
            r["category_id"]: (r["name"], int(r["total"]))
            for r in conn.execute(
                """
                SELECT t.category_id, c.name, SUM(t.amount_paise) AS total
                FROM transactions t
                JOIN categories c ON c.id = t.category_id
                WHERE t.type = 'expense' AND t.date BETWEEN ? AND ?
                GROUP BY t.category_id
                """,
                (start, c_end),
            ).fetchall()
        }
        prev_cats = {
            r["category_id"]: int(r["total"])
            for r in conn.execute(
                """
                SELECT category_id, SUM(amount_paise) AS total
                FROM transactions
                WHERE type = 'expense' AND date BETWEEN ? AND ?
                GROUP BY category_id
                """,
                (p_start, p_end),
            ).fetchall()
        }
        for cid, (cname, c_total) in cur_cats.items():
            p_total = prev_cats.get(cid, 0)
            if p_total > 0:
                inc_pct = ((c_total - p_total) * 100.0) / p_total
                if inc_pct > 20.0:
                    tips.append(
                        {
                            "rule_id": "SA-04",
                            "priority": 4,
                            "severity": "warning",
                            "title": f"{cname} spending is up",
                            "message": f"{cname} is {inc_pct:.1f}% higher than the same days last month ({format_inr(c_total)} vs {format_inr(p_total)}).",
                            "metric": f"+{inc_pct:.1f}% vs last month",
                        }
                    )

        # SA-05: One category exceeds 40% of monthly expenses
        if monthly_expense > 0:
            for _, (cname, c_total) in cur_cats.items():
                share = (c_total * 100.0) / monthly_expense
                if share > 40.0:
                    save10 = c_total // 10
                    tips.append(
                        {
                            "rule_id": "SA-05",
                            "priority": 5,
                            "severity": "info",
                            "title": f"High share in {cname}",
                            "message": f"{cname} makes up {share:.1f}% of your monthly expenses ({format_inr(c_total)}). Cutting it by 10% would save {format_inr(save10)}.",
                            "metric": f"Save {format_inr(save10)}",
                        }
                    )

        # SA-06: 8 or more expenses under ₹100 in the last 7 days
        end_ref = today if is_current_month else dt.date.fromisoformat(end)
        week_start = (end_ref - dt.timedelta(days=6)).isoformat()
        small_row = conn.execute(
            """
            SELECT COUNT(*) AS cnt, COALESCE(SUM(amount_paise), 0) AS total
            FROM transactions
            WHERE type = 'expense' AND amount_paise < 10000 AND date BETWEEN ? AND ?
            """,
            (week_start, end_ref.isoformat()),
        ).fetchone()
        if int(small_row["cnt"]) >= 8:
            tips.append(
                {
                    "rule_id": "SA-06",
                    "priority": 6,
                    "severity": "info",
                    "title": "Many small expenses add up",
                    "message": f"You recorded {int(small_row['cnt'])} expenses under ₹100 in the last 7 days, totalling {format_inr(int(small_row['total']))}.",
                    "metric": f"{int(small_row['cnt'])} small buys",
                }
            )

        # SA-07: Income exists and savings < 10% of it
        if monthly_income > 0:
            savings = monthly_income - monthly_expense
            target_savings = monthly_income // 10
            if savings < target_savings:
                sav_pct = (savings * 100.0) / monthly_income
                tips.append(
                    {
                        "rule_id": "SA-07",
                        "priority": 7,
                        "severity": "warning",
                        "title": "Low savings rate this month",
                        "message": f"Your savings are {format_inr(savings)} ({sav_pct:.1f}% of {format_inr(monthly_income)} income). Aim for at least 10% ({format_inr(target_savings)}).",
                        "metric": f"Target {format_inr(target_savings)}",
                    }
                )
    else:
        tips.append(
            {
                "rule_id": "DATA",
                "priority": 8,
                "severity": "info",
                "title": "Keep recording to unlock pattern advice",
                "message": f"You have {expense_count} expense record(s) this month. Record at least 7 expenses to unlock spending pattern insights (SA-04 to SA-07).",
                "metric": f"{expense_count}/7 records",
            }
        )

    tips.sort(key=lambda t: t["priority"])
    if not tips:
        tips.append(
            {
                "rule_id": "OK",
                "priority": 9,
                "severity": "good",
                "title": "You are on track",
                "message": "Your spending is within budget and no warning rules matched this month. Keep it up!",
                "metric": "Healthy",
            }
        )

    return {
        "month": month_key,
        "expense_count": expense_count,
        "enough_pattern_data": enough_pattern_data,
        "tips": tips,
    }


def generate_chat_reply(conn: sqlite3.Connection, raw_query: str, month_key: str) -> str:
    q = raw_query.strip().lower()
    if not q:
        return "Type a question about your expenses, budget, balance, or savings and I will check your saved records."

    start, end, days_in_month = month_bounds(month_key)
    today = dt.date.today()
    today_iso = today.isoformat()
    week_start_iso = (today - dt.timedelta(days=6)).isoformat()
    days_left = max(1, days_in_month - today.day + 1) if month_key == today.strftime("%Y-%m") else 1

    total_inc = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'income'").fetchone()[0])
    total_exp = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'expense'").fetchone()[0])
    balance = total_inc - total_exp

    month_inc = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'income' AND date BETWEEN ? AND ?", (start, end)).fetchone()[0])
    month_exp = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'expense' AND date BETWEEN ? AND ?", (start, end)).fetchone()[0])
    today_exp = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'expense' AND date = ?", (today_iso,)).fetchone()[0])
    week_exp = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'expense' AND date BETWEEN ? AND ?", (week_start_iso, today_iso)).fetchone()[0])
    expense_count = int(conn.execute("SELECT COUNT(*) FROM transactions WHERE type = 'expense'").fetchone()[0])

    budget_row = conn.execute("SELECT limit_paise FROM budgets WHERE month = ? AND category_id IS NULL", (month_key,)).fetchone()
    overall_budget = int(budget_row["limit_paise"]) if budget_row else None

    cat_expenses = {
        r["name"]: int(r["total"])
        for r in conn.execute(
            "SELECT c.name, SUM(t.amount_paise) AS total FROM transactions t JOIN categories c ON c.id = t.category_id WHERE t.type = 'expense' AND t.date BETWEEN ? AND ? GROUP BY c.id ORDER BY total DESC",
            (start, end),
        ).fetchall()
    }
    cat_budgets = {
        r["name"]: int(r["limit_paise"])
        for r in conn.execute(
            "SELECT c.name, b.limit_paise FROM budgets b JOIN categories c ON c.id = b.category_id WHERE b.month = ?",
            (month_key,),
        ).fetchall()
    }
    savings = month_inc - month_exp

    if any(k in q for k in ("hi", "hello", "hey", "help", "what can you do")) and len(q.split()) <= 5:
        return (
            f"Hello! I am your offline Smart Spend AI assistant.\n\n"
            f"I read your local SQLite records for {month_key}. Try asking:\n"
            "• \"What is my balance?\"\n"
            "• \"How much did I spend on Food?\"\n"
            "• \"What is my remaining budget?\"\n"
            "• \"How can I save more?\""
        )

    for cname in set(cat_expenses.keys()) | set(cat_budgets.keys()):
        if cname.lower() != "other" and cname.lower() in q:
            spent = cat_expenses.get(cname, 0)
            share = (spent * 100.0 / month_exp) if month_exp > 0 else 0.0
            out = f"You spent {format_inr(spent)} on {cname} in {month_key} ({share:.0f}% of monthly expenses)."
            if cname in cat_budgets:
                lim = cat_budgets[cname]
                left = lim - spent
                out += f"\n• Category budget: {format_inr(lim)} ({format_inr(left)} remaining)" if left >= 0 else f"\n• Category budget: {format_inr(lim)} (exceeded by {format_inr(-left)})"
            return out

    if month_inc == 0 and month_exp == 0 and expense_count == 0 and overall_budget is None:
        return "You do not have any transactions or budgets saved yet. Add your first transaction or load sample data to unlock exact answers!"

    if any(k in q for k in ("recent", "latest", "last transaction")):
        rows = conn.execute(
            "SELECT t.type, t.amount_paise, t.date, t.note, c.name AS cname FROM transactions t JOIN categories c ON c.id = t.category_id ORDER BY t.date DESC, t.id DESC LIMIT 4"
        ).fetchall()
        if not rows:
            return "No transactions have been recorded yet."
        lines = [f"• {r['cname']}{(' (' + r['note'] + ')') if r['note'] else ''}: {'+' if r['type']=='income' else '-'}{format_inr(r['amount_paise'])} on {r['date']}" for r in rows]
        return "Here are your most recent transactions:\n" + "\n".join(lines)

    if any(k in q for k in ("summary", "overview", "report", "status")):
        top = next(iter(cat_expenses.items()), None)
        bline = "Budget: Not set"
        if overall_budget:
            left = overall_budget - month_exp
            pct = month_exp * 100.0 / overall_budget
            bline = f"Budget: {pct:.0f}% used, {format_inr(left)} left ({format_inr(max(0, left // days_left))}/day safe)" if left >= 0 else f"Budget: {pct:.0f}% used (over by {format_inr(-left)})"
        tline = f"Top category: {top[0]} ({format_inr(top[1])})" if top else "Top category: None yet"
        return (
            f"Here is your {month_key} summary:\n"
            f"• Overall balance: {format_inr(balance)}\n"
            f"• Income: {format_inr(month_inc)}\n"
            f"• Expenses: {format_inr(month_exp)}\n"
            f"• Net savings: {format_inr(savings)}\n"
            f"• {bline}\n"
            f"• {tline}"
        )

    if any(k in q for k in ("budget", "limit", "daily spend", "per day", "overspent")):
        if not overall_budget:
            return f"You have not set an overall monthly budget for {month_key} yet. So far you spent {format_inr(month_exp)}."
        left = overall_budget - month_exp
        pct = month_exp * 100.0 / overall_budget
        if left < 0:
            return f"You have exceeded your {month_key} budget of {format_inr(overall_budget)} by {format_inr(-left)} ({pct:.0f}% used). Stick to essentials for the remaining {days_left} day(s)."
        safe_daily = left // days_left
        return f"Your {month_key} budget is {format_inr(overall_budget)}.\n• Spent: {format_inr(month_exp)} ({pct:.0f}%)\n• Remaining: {format_inr(left)}\n• Safe daily spend: {format_inr(safe_daily)}/day ({days_left} day(s) left)"

    if any(k in q for k in ("save", "saving", "tip", "advice", "reduce", "cut")):
        top = next(iter(cat_expenses.items()), None)
        msg = []
        if month_inc > 0:
            pct = savings * 100.0 / month_inc
            target = month_inc // 10
            msg.append(f"Your {month_key} savings are {format_inr(savings)} ({pct:.1f}% of {format_inr(month_inc)} income).")
            if savings < target:
                msg.append(f"You need {format_inr(target - savings)} more to reach a 10% savings goal ({format_inr(target)}).")
            else:
                msg.append(f"Great job! You are above the 10% savings target ({format_inr(target)}).")
        else:
            msg.append(f"No income is recorded for {month_key} yet.")
        if top:
            msg.append(f"\nQuick win: {top[0]} is your biggest expense ({format_inr(top[1])}). Cutting it by 10% saves about {format_inr(top[1] // 10)}.")
        return "\n".join(msg)

    if any(k in q for k in ("highest", "biggest", "most", "top", "category", "categories", "breakdown")):
        if not cat_expenses:
            return f"No expenses recorded in {month_key} yet."
        lines = [f"• {k}: {format_inr(v)} ({(v * 100.0 / month_exp):.0f}%)" for k, v in list(cat_expenses.items())[:4]]
        return f"Your top spending categories in {month_key}:\n" + "\n".join(lines)

    if "today" in q:
        return f"Today you have spent {format_inr(today_exp)}."
    if "week" in q or "7 days" in q:
        return f"In the last 7 days, your total expenses are {format_inr(week_exp)}."
    if any(k in q for k in ("income", "allowance", "earned", "received")):
        return f"Your recorded income for {month_key} is {format_inr(month_inc)}. Overall balance is {format_inr(balance)}."
    if any(k in q for k in ("balance", "have left", "money left")):
        return f"Your overall balance (all income minus all expenses) is {format_inr(balance)}."
    if any(k in q for k in ("spend", "spent", "expense", "expenses")):
        return f"Your total expenses for {month_key} are {format_inr(month_exp)}.\n• Today: {format_inr(today_exp)}\n• Last 7 days: {format_inr(week_exp)}"

    return (
        "I did not quite catch that because I work offline using your Smart Spend AI records.\n\n"
        "Try asking:\n"
        "• \"How much did I spend this month?\"\n"
        "• \"What is my remaining budget?\"\n"
        "• \"How can I save more?\"\n"
        "• \"Give me a summary\""
    )


def get_budget_summary(conn: sqlite3.Connection, month_key: str) -> dict[str, Any]:
    start, end, _ = month_bounds(month_key)
    rows = conn.execute(
        """
        SELECT b.id, b.month, b.category_id, b.limit_paise,
               c.name AS category_name, c.icon AS category_icon, c.color AS category_color
        FROM budgets b
        LEFT JOIN categories c ON c.id = b.category_id
        WHERE b.month = ?
        ORDER BY CASE WHEN b.category_id IS NULL THEN 0 ELSE 1 END, c.name
        """,
        (month_key,),
    ).fetchall()

    overall_spent = int(
        conn.execute(
            "SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'expense' AND date BETWEEN ? AND ?",
            (start, end),
        ).fetchone()[0]
    )
    cat_spent_map = {
        r["category_id"]: int(r["total"])
        for r in conn.execute(
            "SELECT category_id, SUM(amount_paise) AS total FROM transactions WHERE type = 'expense' AND date BETWEEN ? AND ? GROUP BY category_id",
            (start, end),
        ).fetchall()
    }

    overall = None
    categories = []
    for r in rows:
        limit_p = int(r["limit_paise"])
        spent_p = overall_spent if r["category_id"] is None else cat_spent_map.get(r["category_id"], 0)
        rem_p = limit_p - spent_p
        pct = (spent_p * 100.0 / limit_p) if limit_p > 0 else 0.0
        status = "exceeded" if pct >= 100 else ("warning" if pct >= 80 else "ok")
        item = {
            "id": r["id"],
            "month": r["month"],
            "category_id": r["category_id"],
            "category_name": r["category_name"] or "Overall monthly budget",
            "category_icon": r["category_icon"] or "🎯",
            "category_color": r["category_color"] or "#005C55",
            "limit_paise": limit_p,
            "spent_paise": spent_p,
            "remaining_paise": rem_p,
            "percent_used": round(pct, 1),
            "status": status,
        }
        if r["category_id"] is None:
            overall = item
        else:
            categories.append(item)

    p_month = prev_month_key(month_key)
    prev_count = int(
        conn.execute("SELECT COUNT(*) FROM budgets WHERE month = ?", (p_month,)).fetchone()[0]
    )
    return {
        "month": month_key,
        "overall": overall,
        "categories": categories,
        "has_previous_month_budget": prev_count > 0,
        "previous_month": p_month,
    }


class SmartSpendHandler(SimpleHTTPRequestHandler):
    def __init__(self, *args: Any, **kwargs: Any) -> None:
        super().__init__(*args, directory=str(BASE_DIR), **kwargs)

    def log_message(self, format: str, *args: Any) -> None:  # noqa: A002
        # Keep console output concise.
        if args and str(args[0]).startswith(("GET /api", "POST /api", "PUT /api", "DELETE /api")):
            sys.stderr.write(f"[API] {format % args}\n")

    def _send_json(self, data: Any, status: int = 200) -> None:
        body = json.dumps(data, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _read_json(self) -> dict[str, Any]:
        length = int(self.headers.get("Content-Length", "0"))
        if length == 0:
            return {}
        raw = self.rfile.read(length)
        return json.loads(raw.decode("utf-8"))

    def do_GET(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        qs = urllib.parse.parse_qs(parsed.query)

        if not path.startswith("/api/"):
            return super().do_GET()

        try:
            with get_conn() as conn:
                if path == "/api/health":
                    return self._send_json({"ok": True, "db": str(DB_PATH)})

                if path == "/api/dashboard":
                    month = qs.get("month", [current_month_key()])[0]
                    start, end, days_in_month = month_bounds(month)
                    total_inc = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'income'").fetchone()[0])
                    total_exp = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'expense'").fetchone()[0])
                    month_inc = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'income' AND date BETWEEN ? AND ?", (start, end)).fetchone()[0])
                    month_exp = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'expense' AND date BETWEEN ? AND ?", (start, end)).fetchone()[0])

                    recent = [
                        dict(r)
                        for r in conn.execute(
                            """
                            SELECT t.*, c.name AS category_name, c.icon AS category_icon, c.color AS category_color
                            FROM transactions t
                            JOIN categories c ON c.id = t.category_id
                            ORDER BY t.date DESC, t.id DESC
                            LIMIT 5
                            """
                        ).fetchall()
                    ]
                    budget_summary = get_budget_summary(conn, month)
                    advisor = evaluate_advisor(conn, month)
                    unread_alerts = int(conn.execute("SELECT COUNT(*) FROM alerts WHERE is_read = 0").fetchone()[0])
                    today = dt.date.today()
                    days_left = max(1, days_in_month - today.day + 1) if month == today.strftime("%Y-%m") else 1
                    return self._send_json(
                        {
                            "month": month,
                            "balance_paise": total_inc - total_exp,
                            "monthly_income_paise": month_inc,
                            "monthly_expense_paise": month_exp,
                            "monthly_net_paise": month_inc - month_exp,
                            "days_left": days_left,
                            "budget": budget_summary["overall"],
                            "recent_transactions": recent,
                            "top_advice": advisor["tips"][0] if advisor["tips"] else None,
                            "unread_alerts": unread_alerts,
                        }
                    )

                if path == "/api/categories":
                    ctype = qs.get("type", [None])[0]
                    if ctype in ("income", "expense"):
                        rows = conn.execute(
                            """
                            SELECT c.*,
                                   (SELECT COUNT(*) FROM transactions t WHERE t.category_id = c.id) +
                                   (SELECT COUNT(*) FROM budgets b WHERE b.category_id = c.id) AS usage_count
                            FROM categories c
                            WHERE c.type = ?
                            ORDER BY c.is_default DESC, c.name
                            """,
                            (ctype,),
                        ).fetchall()
                    else:
                        rows = conn.execute(
                            """
                            SELECT c.*,
                                   (SELECT COUNT(*) FROM transactions t WHERE t.category_id = c.id) +
                                   (SELECT COUNT(*) FROM budgets b WHERE b.category_id = c.id) AS usage_count
                            FROM categories c
                            ORDER BY c.type, c.is_default DESC, c.name
                            """
                        ).fetchall()
                    return self._send_json({"categories": [dict(r) for r in rows]})

                if path == "/api/transactions":
                    clauses = []
                    params: list[Any] = []
                    q = qs.get("q", [""])[0].strip()
                    ttype = qs.get("type", [""])[0].strip()
                    cat_id = qs.get("category_id", [""])[0].strip()
                    d_from = qs.get("from", [""])[0].strip()
                    d_to = qs.get("to", [""])[0].strip()
                    if q:
                        clauses.append("(lower(t.note) LIKE ? OR lower(c.name) LIKE ?)")
                        like = f"%{q.lower()}%"
                        params.extend([like, like])
                    if ttype in ("income", "expense"):
                        clauses.append("t.type = ?")
                        params.append(ttype)
                    if cat_id.isdigit():
                        clauses.append("t.category_id = ?")
                        params.append(int(cat_id))
                    if d_from:
                        clauses.append("t.date >= ?")
                        params.append(d_from)
                    if d_to:
                        clauses.append("t.date <= ?")
                        params.append(d_to)
                    where_sql = ("WHERE " + " AND ".join(clauses)) if clauses else ""
                    rows = conn.execute(
                        f"""
                        SELECT t.*, c.name AS category_name, c.icon AS category_icon, c.color AS category_color
                        FROM transactions t
                        JOIN categories c ON c.id = t.category_id
                        {where_sql}
                        ORDER BY t.date DESC, t.id DESC
                        """,
                        params,
                    ).fetchall()
                    return self._send_json({"transactions": [dict(r) for r in rows]})

                if path == "/api/budgets":
                    month = qs.get("month", [current_month_key()])[0]
                    return self._send_json(get_budget_summary(conn, month))

                if path == "/api/analytics":
                    mode = qs.get("mode", ["monthly"])[0]
                    ref_str = qs.get("date", [today_str()])[0]
                    ref_date = dt.date.fromisoformat(ref_str)

                    if mode == "daily":
                        start_d = end_d = ref_date
                        label = ref_date.strftime("%d %b %Y")
                        bar_days = [ref_date]
                    elif mode == "weekly":
                        # BR-05: week starts on Monday
                        start_d = ref_date - dt.timedelta(days=ref_date.weekday())
                        end_d = start_d + dt.timedelta(days=6)
                        label = f"{start_d.strftime('%d %b')} – {end_d.strftime('%d %b %Y')}"
                        bar_days = [start_d + dt.timedelta(days=i) for i in range(7)]
                    else:
                        mode = "monthly"
                        days = calendar.monthrange(ref_date.year, ref_date.month)[1]
                        start_d = ref_date.replace(day=1)
                        end_d = ref_date.replace(day=days)
                        label = ref_date.strftime("%B %Y")
                        bar_days = [start_d + dt.timedelta(days=i) for i in range(days)]

                    s_iso, e_iso = start_d.isoformat(), end_d.isoformat()
                    inc_p = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'income' AND date BETWEEN ? AND ?", (s_iso, e_iso)).fetchone()[0])
                    exp_p = int(conn.execute("SELECT COALESCE(SUM(amount_paise), 0) FROM transactions WHERE type = 'expense' AND date BETWEEN ? AND ?", (s_iso, e_iso)).fetchone()[0])

                    cat_rows = [
                        dict(r)
                        for r in conn.execute(
                            """
                            SELECT c.id AS category_id, c.name, c.icon, c.color, SUM(t.amount_paise) AS total_paise
                            FROM transactions t
                            JOIN categories c ON c.id = t.category_id
                            WHERE t.type = 'expense' AND t.date BETWEEN ? AND ?
                            GROUP BY c.id
                            ORDER BY total_paise DESC
                            """,
                            (s_iso, e_iso),
                        ).fetchall()
                    ]
                    for r in cat_rows:
                        r["percent"] = round((r["total_paise"] * 100.0 / exp_p), 1) if exp_p > 0 else 0.0

                    daily_totals = {
                        r["date"]: int(r["total"])
                        for r in conn.execute(
                            "SELECT date, SUM(amount_paise) AS total FROM transactions WHERE type = 'expense' AND date BETWEEN ? AND ? GROUP BY date",
                            (s_iso, e_iso),
                        ).fetchall()
                    }
                    bars = [
                        {
                            "date": d.isoformat(),
                            "label": d.strftime("%a") if mode == "weekly" else str(d.day),
                            "amount_paise": daily_totals.get(d.isoformat(), 0),
                        }
                        for d in bar_days
                    ]
                    day_txns = (
                        [
                            dict(r)
                            for r in conn.execute(
                                """
                                SELECT t.*, c.name AS category_name, c.icon AS category_icon, c.color AS category_color
                                FROM transactions t
                                JOIN categories c ON c.id = t.category_id
                                WHERE t.date BETWEEN ? AND ?
                                ORDER BY t.date DESC, t.id DESC
                                """,
                                (s_iso, e_iso),
                            ).fetchall()
                        ]
                        if mode == "daily"
                        else []
                    )
                    return self._send_json(
                        {
                            "mode": mode,
                            "start": s_iso,
                            "end": e_iso,
                            "label": label,
                            "income_paise": inc_p,
                            "expense_paise": exp_p,
                            "net_paise": inc_p - exp_p,
                            "categories": cat_rows,
                            "bars": bars,
                            "transactions": day_txns,
                        }
                    )

                if path == "/api/advisor":
                    month = qs.get("month", [current_month_key()])[0]
                    return self._send_json(evaluate_advisor(conn, month))

                if path == "/api/chat":
                    rows = [
                        dict(r)
                        for r in conn.execute(
                            "SELECT id, sender, message, created_at FROM chat_messages ORDER BY id ASC"
                        ).fetchall()
                    ]
                    return self._send_json({"messages": rows})

                if path == "/api/alerts":
                    rows = [
                        dict(r)
                        for r in conn.execute(
                            """
                            SELECT a.*, c.name AS category_name
                            FROM alerts a
                            LEFT JOIN categories c ON c.id = a.category_id
                            ORDER BY a.created_at DESC, a.id DESC
                            """
                        ).fetchall()
                    ]
                    return self._send_json({"alerts": rows})

                if path == "/api/settings":
                    rows = conn.execute("SELECT key, value FROM settings").fetchall()
                    data = {r["key"]: r["value"] for r in rows}
                    return self._send_json(
                        {
                            "theme_mode": data.get("theme_mode", "light"),
                            "notifications_enabled": data.get("notifications_enabled", "true") == "true",
                        }
                    )

                return self._send_json({"error": "Not found"}, 404)
        except Exception as exc:
            return self._send_json({"error": str(exc)}, 500)

    def do_POST(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        try:
            body = self._read_json()
            with get_conn() as conn:
                if path == "/api/transactions":
                    ttype = str(body.get("type", "")).strip()
                    if ttype not in ("income", "expense"):
                        return self._send_json({"error": "Choose income or expense"}, 400)
                    paise = parse_amount_to_paise(body.get("amount"))
                    cat_id = body.get("category_id")
                    if not str(cat_id).isdigit():
                        return self._send_json({"error": "Choose a category"}, 400)
                    cat = conn.execute("SELECT id, type FROM categories WHERE id = ?", (int(cat_id),)).fetchone()
                    if not cat or cat["type"] != ttype:
                        return self._send_json({"error": "Choose a matching category"}, 400)
                    tdate = validate_date(body.get("date"))
                    note = str(body.get("note", "")).strip()
                    if len(note) > MAX_NOTE_LENGTH:
                        return self._send_json({"error": "Note is too long"}, 400)
                    ts = now_iso()
                    cur = conn.execute(
                        "INSERT INTO transactions (type, amount_paise, category_id, date, note, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
                        (ttype, paise, int(cat_id), tdate, note, ts, ts),
                    )
                    new_alerts = check_and_sync_budget_alerts(conn, tdate[:7])
                    conn.commit()
                    return self._send_json({"id": cur.lastrowid, "new_alerts": new_alerts}, 201)

                if path == "/api/categories":
                    name = str(body.get("name", "")).strip()
                    ctype = str(body.get("type", "")).strip()
                    icon = str(body.get("icon", "🏷️")).strip() or "🏷️"
                    color = str(body.get("color", "#0F766E")).strip() or "#0F766E"
                    if not (1 <= len(name) <= MAX_CATEGORY_NAME_LENGTH):
                        return self._send_json({"error": "Enter a category name (1–30 characters)"}, 400)
                    if ctype not in ("income", "expense"):
                        return self._send_json({"error": "Choose income or expense"}, 400)
                    try:
                        cur = conn.execute(
                            "INSERT INTO categories (name, type, icon, color, is_default) VALUES (?, ?, ?, ?, 0)",
                            (name, ctype, icon, color),
                        )
                        conn.commit()
                    except sqlite3.IntegrityError:
                        return self._send_json({"error": "Enter a different name (already exists)"}, 400)
                    return self._send_json({"id": cur.lastrowid}, 201)

                if path == "/api/budgets":
                    month = str(body.get("month", current_month_key())).strip()
                    paise = parse_amount_to_paise(body.get("limit"))
                    raw_cat = body.get("category_id")
                    cat_id = int(raw_cat) if raw_cat not in (None, "", "null") else None
                    if cat_id is not None:
                        existing = conn.execute(
                            "SELECT id FROM budgets WHERE month = ? AND category_id = ?",
                            (month, cat_id),
                        ).fetchone()
                        if existing:
                            conn.execute("UPDATE budgets SET limit_paise = ? WHERE id = ?", (paise, existing["id"]))
                        else:
                            conn.execute("INSERT INTO budgets (month, category_id, limit_paise) VALUES (?, ?, ?)", (month, cat_id, paise))
                    else:
                        existing = conn.execute(
                            "SELECT id FROM budgets WHERE month = ? AND category_id IS NULL",
                            (month,),
                        ).fetchone()
                        if existing:
                            conn.execute("UPDATE budgets SET limit_paise = ? WHERE id = ?", (paise, existing["id"]))
                        else:
                            conn.execute("INSERT INTO budgets (month, category_id, limit_paise) VALUES (?, NULL, ?)", (month, paise))
                    new_alerts = check_and_sync_budget_alerts(conn, month)
                    conn.commit()
                    return self._send_json({"ok": True, "new_alerts": new_alerts})

                if path == "/api/budgets/copy-previous":
                    month = str(body.get("month", current_month_key())).strip()
                    pm = prev_month_key(month)
                    prev_rows = conn.execute(
                        "SELECT category_id, limit_paise FROM budgets WHERE month = ?",
                        (pm,),
                    ).fetchall()
                    if not prev_rows:
                        return self._send_json({"error": "No budget found in previous month"}, 400)
                    copied = 0
                    for r in prev_rows:
                        cid = r["category_id"]
                        if cid is None:
                            exists = conn.execute("SELECT 1 FROM budgets WHERE month = ? AND category_id IS NULL", (month,)).fetchone()
                        else:
                            exists = conn.execute("SELECT 1 FROM budgets WHERE month = ? AND category_id = ?", (month, cid)).fetchone()
                        if not exists:
                            conn.execute("INSERT INTO budgets (month, category_id, limit_paise) VALUES (?, ?, ?)", (month, cid, r["limit_paise"]))
                            copied += 1
                    new_alerts = check_and_sync_budget_alerts(conn, month)
                    conn.commit()
                    return self._send_json({"copied": copied, "new_alerts": new_alerts})

                if path.startswith("/api/alerts/") and path.endswith("/read"):
                    aid = path.split("/")[3]
                    if aid.isdigit():
                        conn.execute("UPDATE alerts SET is_read = 1 WHERE id = ?", (int(aid),))
                        conn.commit()
                    return self._send_json({"ok": True})

                if path == "/api/reset":
                    conn.execute("DELETE FROM chat_messages")
                    conn.execute("DELETE FROM alerts")
                    conn.execute("DELETE FROM budgets")
                    conn.execute("DELETE FROM transactions")
                    conn.execute("DELETE FROM categories")
                    seed_default_categories(conn)
                    conn.commit()
                    return self._send_json({"ok": True})

                if path == "/api/chat":
                    msg_text = str(body.get("message", "")).strip()
                    month = str(body.get("month", current_month_key())).strip()
                    if not msg_text:
                        return self._send_json({"error": "Enter a message"}, 400)
                    ts_user = now_iso()
                    cur_u = conn.execute(
                        "INSERT INTO chat_messages (sender, message, created_at) VALUES ('user', ?, ?)",
                        (msg_text, ts_user),
                    )
                    reply_text = generate_chat_reply(conn, msg_text, month)
                    ts_bot = now_iso()
                    cur_b = conn.execute(
                        "INSERT INTO chat_messages (sender, message, created_at) VALUES ('assistant', ?, ?)",
                        (reply_text, ts_bot),
                    )
                    conn.commit()
                    return self._send_json(
                        {
                            "user_message": {"id": cur_u.lastrowid, "sender": "user", "message": msg_text, "created_at": ts_user},
                            "assistant_message": {"id": cur_b.lastrowid, "sender": "assistant", "message": reply_text, "created_at": ts_bot},
                        },
                        201,
                    )

                if path == "/api/seed-sample":
                    # Seeds SRS §15.2 sample data for the current month (exact totals: ₹8,000 income, ₹3,659 expense, ₹4,341 balance)
                    today = dt.date.today()
                    ym = today.strftime("%Y-%m")
                    def clamp_date(day_num: int) -> str:
                        d = min(day_num, today.day)
                        return f"{ym}-{d:02d}"
                    def cat_id(name: str, ctype: str) -> int:
                        return int(conn.execute("SELECT id FROM categories WHERE lower(name) = lower(?) AND type = ?", (name, ctype)).fetchone()[0])
                    ts = now_iso()
                    sample = [
                        ("income", 800000, cat_id("Allowance", "income"), clamp_date(1), "Monthly allowance"),
                        ("expense", 300000, cat_id("Rent", "expense"), clamp_date(2), "Hostel / PG rent"),
                        ("expense", 12000, cat_id("Food", "expense"), clamp_date(3), "Mess & lunch"),
                        ("expense", 6000, cat_id("Travel", "expense"), clamp_date(4), "Campus bus pass"),
                        ("expense", 29900, cat_id("Recharge", "expense"), clamp_date(5), "Monthly mobile pack"),
                        ("expense", 18000, cat_id("Stationery", "expense"), clamp_date(6), "Notebooks & pens"),
                    ]
                    for ttype, paise, cid, dstr, note in sample:
                        conn.execute(
                            "INSERT INTO transactions (type, amount_paise, category_id, date, note, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
                            (ttype, paise, cid, dstr, note, ts, ts),
                        )
                    # Add a ₹6,000 overall budget if none exists
                    if not conn.execute("SELECT 1 FROM budgets WHERE month = ? AND category_id IS NULL", (ym,)).fetchone():
                        conn.execute("INSERT INTO budgets (month, category_id, limit_paise) VALUES (?, NULL, 600000)", (ym,))
                    check_and_sync_budget_alerts(conn, ym)
                    conn.commit()
                    return self._send_json({"ok": True, "inserted": len(sample)})

                return self._send_json({"error": "Not found"}, 404)
        except ValueError as exc:
            return self._send_json({"error": str(exc)}, 400)
        except Exception as exc:
            return self._send_json({"error": str(exc)}, 500)

    def do_PUT(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        try:
            body = self._read_json()
            with get_conn() as conn:
                if path.startswith("/api/transactions/"):
                    tid_str = path.split("/")[-1]
                    if not tid_str.isdigit():
                        return self._send_json({"error": "Invalid transaction ID"}, 400)
                    tid = int(tid_str)
                    old = conn.execute("SELECT date FROM transactions WHERE id = ?", (tid,)).fetchone()
                    if not old:
                        return self._send_json({"error": "Transaction not found"}, 404)
                    ttype = str(body.get("type", "")).strip()
                    if ttype not in ("income", "expense"):
                        return self._send_json({"error": "Choose income or expense"}, 400)
                    paise = parse_amount_to_paise(body.get("amount"))
                    cat_id = body.get("category_id")
                    if not str(cat_id).isdigit():
                        return self._send_json({"error": "Choose a category"}, 400)
                    cat = conn.execute("SELECT id, type FROM categories WHERE id = ?", (int(cat_id),)).fetchone()
                    if not cat or cat["type"] != ttype:
                        return self._send_json({"error": "Choose a matching category"}, 400)
                    tdate = validate_date(body.get("date"))
                    note = str(body.get("note", "")).strip()
                    if len(note) > MAX_NOTE_LENGTH:
                        return self._send_json({"error": "Note is too long"}, 400)
                    conn.execute(
                        "UPDATE transactions SET type = ?, amount_paise = ?, category_id = ?, date = ?, note = ?, updated_at = ? WHERE id = ?",
                        (ttype, paise, int(cat_id), tdate, note, now_iso(), tid),
                    )
                    months = {old["date"][:7], tdate[:7]}
                    new_alerts = []
                    for m in months:
                        new_alerts.extend(check_and_sync_budget_alerts(conn, m))
                    conn.commit()
                    return self._send_json({"ok": True, "new_alerts": new_alerts})

                if path == "/api/settings":
                    if "theme_mode" in body and body["theme_mode"] in ("light", "dark", "system"):
                        conn.execute("INSERT OR REPLACE INTO settings (key, value) VALUES ('theme_mode', ?)", (body["theme_mode"],))
                    if "notifications_enabled" in body:
                        val = "true" if body["notifications_enabled"] else "false"
                        conn.execute("INSERT OR REPLACE INTO settings (key, value) VALUES ('notifications_enabled', ?)", (val,))
                    conn.commit()
                    return self._send_json({"ok": True})

                return self._send_json({"error": "Not found"}, 404)
        except ValueError as exc:
            return self._send_json({"error": str(exc)}, 400)
        except Exception as exc:
            return self._send_json({"error": str(exc)}, 500)

    def do_DELETE(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        try:
            with get_conn() as conn:
                if path.startswith("/api/transactions/"):
                    tid_str = path.split("/")[-1]
                    if not tid_str.isdigit():
                        return self._send_json({"error": "Invalid transaction ID"}, 400)
                    tid = int(tid_str)
                    old = conn.execute("SELECT date FROM transactions WHERE id = ?", (tid,)).fetchone()
                    if not old:
                        return self._send_json({"error": "Transaction not found"}, 404)
                    conn.execute("DELETE FROM transactions WHERE id = ?", (tid,))
                    check_and_sync_budget_alerts(conn, old["date"][:7])
                    conn.commit()
                    return self._send_json({"ok": True})

                if path.startswith("/api/budgets/"):
                    bid_str = path.split("/")[-1]
                    if not bid_str.isdigit():
                        return self._send_json({"error": "Invalid budget ID"}, 400)
                    bid = int(bid_str)
                    old = conn.execute("SELECT month, category_id FROM budgets WHERE id = ?", (bid,)).fetchone()
                    if not old:
                        return self._send_json({"error": "Budget not found"}, 404)
                    conn.execute("DELETE FROM budgets WHERE id = ?", (bid,))
                    if old["category_id"] is None:
                        conn.execute("DELETE FROM alerts WHERE month = ? AND category_id IS NULL", (old["month"],))
                    else:
                        conn.execute("DELETE FROM alerts WHERE month = ? AND category_id = ?", (old["month"], old["category_id"]))
                    conn.commit()
                    return self._send_json({"ok": True})

                if path == "/api/chat":
                    conn.execute("DELETE FROM chat_messages")
                    conn.commit()
                    return self._send_json({"ok": True})

                if path.startswith("/api/categories/"):
                    cid_str = path.split("/")[-1]
                    if not cid_str.isdigit():
                        return self._send_json({"error": "Invalid category ID"}, 400)
                    cid = int(cid_str)
                    used_t = int(conn.execute("SELECT COUNT(*) FROM transactions WHERE category_id = ?", (cid,)).fetchone()[0])
                    used_b = int(conn.execute("SELECT COUNT(*) FROM budgets WHERE category_id = ?", (cid,)).fetchone()[0])
                    if used_t > 0 or used_b > 0:
                        return self._send_json({"error": "Cannot delete a category used by a transaction or budget."}, 400)
                    conn.execute("DELETE FROM categories WHERE id = ?", (cid,))
                    conn.commit()
                    return self._send_json({"ok": True})

                return self._send_json({"error": "Not found"}, 404)
        except Exception as exc:
            return self._send_json({"error": str(exc)}, 500)


def main() -> None:
    init_db()
    server = ThreadingHTTPServer((HOST, PORT), SmartSpendHandler)
    print(f"Smart Spend AI running at http://{HOST}:{PORT} (SQLite DB: {DB_PATH})", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down.")
        server.server_close()


if __name__ == "__main__":
    main()
