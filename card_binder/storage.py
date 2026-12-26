"""本地 SQLite 存储：账号、卡密任务、运行日志。"""
from __future__ import annotations

import json
import sqlite3
import sys
import threading
import time
from datetime import datetime
from pathlib import Path
from typing import Any

from .config import DB_PATH, DATA_DIR


STATUS_PENDING = "pending"
STATUS_RUNNING = "running"
STATUS_SUCCESS = "success"
STATUS_FAILED = "failed"
STATUS_CAPTCHA = "captcha"
STATUS_SKIPPED = "skipped"

ACTIVE_STATUSES = (STATUS_PENDING, STATUS_RUNNING, STATUS_CAPTCHA)


def now_text() -> str:
    return datetime.now().strftime("%Y-%m-%d %H:%M:%S")


class Storage:
    def __init__(self, db_path: Path | str = DB_PATH, log_path: Path | None = None) -> None:
        self.db_path = Path(db_path)
        self.db_path.parent.mkdir(parents=True, exist_ok=True)
        self.log_path = Path(log_path) if log_path else DATA_DIR / "binder.log"
        self._lock = threading.RLock()
        self._conn = sqlite3.connect(str(self.db_path), check_same_thread=False)
        self._conn.row_factory = sqlite3.Row
        self._init_schema()

    def _init_schema(self) -> None:
        with self._lock:
            self._conn.executescript(
                """
                CREATE TABLE IF NOT EXISTS accounts (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    name TEXT NOT NULL,
                    site TEXT NOT NULL,
                    login_url TEXT NOT NULL DEFAULT '',
                    bind_url TEXT NOT NULL DEFAULT '',
                    cookies_json TEXT NOT NULL DEFAULT '[]',
                    profile_dir TEXT NOT NULL DEFAULT '',
                    status TEXT NOT NULL DEFAULT 'unknown',
                    last_checked TEXT NOT NULL DEFAULT '',
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );
                CREATE TABLE IF NOT EXISTS bind_orders (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    batch_id TEXT NOT NULL DEFAULT '',
                    account_id INTEGER,
                    account_name TEXT NOT NULL DEFAULT '',
                    site TEXT NOT NULL,
                    card_no TEXT NOT NULL DEFAULT '',
                    card_pwd TEXT NOT NULL,
                    status TEXT NOT NULL DEFAULT 'pending',
                    message TEXT NOT NULL DEFAULT '',
                    attempts INTEGER NOT NULL DEFAULT 0,
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );
                CREATE INDEX IF NOT EXISTS idx_orders_status ON bind_orders(status, id);
                CREATE INDEX IF NOT EXISTS idx_orders_batch ON bind_orders(batch_id);
                CREATE TABLE IF NOT EXISTS runtime_logs (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    level TEXT NOT NULL DEFAULT 'INFO',
                    message TEXT NOT NULL,
                    created_at TEXT NOT NULL
                );
                """
            )
            self._conn.commit()

    def close(self) -> None:
        with self._lock:
            self._conn.close()

    def log(self, message: str, level: str = "INFO") -> None:
        stamp = now_text()
        with self._lock:
            self._conn.execute(
                "INSERT INTO runtime_logs(level, message, created_at) VALUES (?, ?, ?)",
                (level, stamp, message),
            )
            self._conn.commit()
        line = f"[{stamp}] [{level}] {message}"
        try:
            print(line, flush=True)
        except UnicodeEncodeError:
            try:
                sys.stdout.buffer.write((line + "\n").encode("utf-8", errors="replace"))
                sys.stdout.buffer.flush()
            except Exception:
                pass
        try:
            self.log_path.parent.mkdir(parents=True, exist_ok=True)
            for attempt in range(3):
                try:
                    with self.log_path.open("a", encoding="utf-8") as handle:
                        handle.write(line + "\n")
                    break
                except OSError:
                    time.sleep(0.05)
        except OSError:
            pass

    def recent_logs(self, limit: int = 100) -> list[dict[str, Any]]:
        with self._lock:
            rows = self._conn.execute(
                "SELECT * FROM runtime_logs ORDER BY id DESC LIMIT ?", (limit,)
            ).fetchall()
        return [dict(row) for row in reversed(rows)]

    def clear_logs(self) -> None:
        with self._lock:
            self._conn.execute("DELETE FROM runtime_logs")
            self._conn.commit()

    def add_account(
        self,
        name: str,
        site: str,
        login_url: str = "",
        bind_url: str = "",
        cookies: list[dict[str, Any]] | None = None,
        profile_dir: str = "",
        status: str = "unknown",
    ) -> int:
        stamp = now_text()
        with self._lock:
            cursor = self._conn.execute(
                """INSERT INTO accounts
                   (name, site, login_url, bind_url, cookies_json, profile_dir, status,
                    last_checked, created_at, updated_at)
                   VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
                (
                    name.strip(),
                    site,
                    login_url.strip(),
                    bind_url.strip(),
                    json.dumps(cookies or [], ensure_ascii=False),
                    profile_dir,
                    status,
                    stamp if status != "unknown" else "",
                    stamp,
                    stamp,
                ),
            )
            self._conn.commit()
            return int(cursor.lastrowid)

    def update_account(
        self,
        account_id: int,
        *,
        name: str | None = None,
        login_url: str | None = None,
        bind_url: str | None = None,
        cookies: list[dict[str, Any]] | None = None,
        profile_dir: str | None = None,
        status: str | None = None,
    ) -> None:
        fields: dict[str, Any] = {}
        if name is not None:
            fields["name"] = name.strip()
        if login_url is not None:
            fields["login_url"] = login_url.strip()
        if bind_url is not None:
            fields["bind_url"] = bind_url.strip()
        if cookies is not None:
            fields["cookies_json"] = json.dumps(cookies, ensure_ascii=False)
        if profile_dir is not None:
            fields["profile_dir"] = profile_dir
        if status is not None:
            fields["status"] = status
            fields["last_checked"] = now_text()
        fields["updated_at"] = now_text()
        assignments = ", ".join(f"{key} = ?" for key in fields)
        with self._lock:
            self._conn.execute(
                f"UPDATE accounts SET {assignments} WHERE id = ?",
                (*fields.values(), account_id),
            )
            self._conn.commit()

    def delete_account(self, account_id: int) -> None:
        with self._lock:
            self._conn.execute("DELETE FROM accounts WHERE id = ?", (account_id,))
            self._conn.commit()

    def get_account(self, account_id: int) -> dict[str, Any] | None:
        with self._lock:
            row = self._conn.execute(
                "SELECT * FROM accounts WHERE id = ?", (account_id,)
            ).fetchone()
        if row is None:
            return None
        data = dict(row)
        data["cookies"] = json.loads(data.pop("cookies_json") or "[]")
        return data

    def list_accounts(self, site: str | None = None) -> list[dict[str, Any]]:
        with self._lock:
            if site:
                rows = self._conn.execute(
                    "SELECT * FROM accounts WHERE site = ? ORDER BY id", (site,)
                ).fetchall()
            else:
                rows = self._conn.execute("SELECT * FROM accounts ORDER BY id").fetchall()
        result = []
        for row in rows:
            data = dict(row)
            data["cookies"] = json.loads(data.pop("cookies_json") or "[]")
            result.append(data)
        return result

    def import_orders(
        self,
        cards: list[tuple[str, str]],
        site: str,
        account_id: int | None,
        account_name: str,
        batch_id: str,
    ) -> int:
        stamp = now_text()
        with self._lock:
            self._conn.executemany(
                """INSERT INTO bind_orders
                   (batch_id, account_id, account_name, site, card_no, card_pwd,
                    status, message, attempts, created_at, updated_at)
                   VALUES (?, ?, ?, ?, ?, ?, 'pending', '', 0, ?, ?)""",
                [
                    (batch_id, account_id, account_name, site, card_no.strip(), card_pwd.strip(), stamp, stamp)
                    for card_no, card_pwd in cards
                ],
            )
            self._conn.commit()
            return len(cards)

    def claim_next_order(self) -> dict[str, Any] | None:
        stamp = now_text()
        with self._lock:
            row = self._conn.execute(
                "SELECT * FROM bind_orders WHERE status = 'pending' ORDER BY id LIMIT 1"
            ).fetchone()
            if row is None:
                return None
            self._conn.execute(
                "UPDATE bind_orders SET status = 'running', attempts = attempts + 1, updated_at = ? WHERE id = ?",
                (stamp, row["id"]),
            )
            self._conn.commit()
            data = dict(row)
            data["status"] = STATUS_RUNNING
            data["attempts"] = int(data["attempts"]) + 1
            return data

    def finish_order(self, order_id: int, status: str, message: str) -> None:
        with self._lock:
            self._conn.execute(
                "UPDATE bind_orders SET status = ?, message = ?, updated_at = ? WHERE id = ?",
                (status, message[:1000], now_text(), order_id),
            )
            self._conn.commit()

    def requeue_captcha_orders(self) -> int:
        with self._lock:
            cursor = self._conn.execute(
                "UPDATE bind_orders SET status = 'pending', message = '等待人工验证后重试', updated_at = ? WHERE status = 'captcha'",
                (now_text(),),
            )
            self._conn.commit()
            return cursor.rowcount

    def reset_failed_orders(self, batch_id: str | None = None) -> int:
        with self._lock:
            if batch_id:
                cursor = self._conn.execute(
                    "UPDATE bind_orders SET status = 'pending', message = '', updated_at = ? WHERE status IN ('failed', 'captcha') AND batch_id = ?",
                    (now_text(), batch_id),
                )
            else:
                cursor = self._conn.execute(
                    "UPDATE bind_orders SET status = 'pending', message = '', updated_at = ? WHERE status IN ('failed', 'captcha')",
                    (now_text(),),
                )
            self._conn.commit()
            return cursor.rowcount

    def clear_orders(self, status: str | None = None) -> int:
        with self._lock:
            if status:
                cursor = self._conn.execute("DELETE FROM bind_orders WHERE status = ?", (status,))
            else:
                cursor = self._conn.execute("DELETE FROM bind_orders")
            self._conn.commit()
            return cursor.rowcount

    def list_orders(
        self,
        site: str | None = None,
        status: str | None = None,
        limit: int = 1000,
    ) -> list[dict[str, Any]]:
        clauses = []
        params: list[Any] = []
        if site:
            clauses.append("site = ?")
            params.append(site)
        if status:
            clauses.append("status = ?")
            params.append(status)
        where = f"WHERE {' AND '.join(clauses)}" if clauses else ""
        params.append(limit)
        with self._lock:
            rows = self._conn.execute(
                f"SELECT * FROM bind_orders {where} ORDER BY id DESC LIMIT ?", params
            ).fetchall()
        return [dict(row) for row in rows]

    def stats(self) -> dict[str, int]:
        with self._lock:
            rows = self._conn.execute(
                "SELECT status, COUNT(*) AS count FROM bind_orders GROUP BY status"
            ).fetchall()
        counts = {STATUS_PENDING: 0, STATUS_RUNNING: 0, STATUS_SUCCESS: 0,
                  STATUS_FAILED: 0, STATUS_CAPTCHA: 0, STATUS_SKIPPED: 0}
        for row in rows:
            counts[row["status"]] = int(row["count"])
        counts["total"] = sum(counts.values())
        return counts

    def export_orders_csv(self, target: Path) -> int:
        import csv

        rows = self.list_orders(limit=100000)
        target.parent.mkdir(parents=True, exist_ok=True)
        with target.open("w", encoding="utf-8-sig", newline="") as handle:
            writer = csv.DictWriter(
                handle,
                fieldnames=["id", "batch_id", "account_name", "site", "card_no",
                            "card_pwd", "status", "message", "attempts", "created_at", "updated_at"],
            )
            writer.writeheader()
            writer.writerows(rows)
        return len(rows)

    def export_orders_excel(self, target: Path) -> int:
        import pandas as pd

        rows = self.list_orders(limit=100000)
        target.parent.mkdir(parents=True, exist_ok=True)
        pd.DataFrame(rows).to_excel(target, index=False)
        return len(rows)
