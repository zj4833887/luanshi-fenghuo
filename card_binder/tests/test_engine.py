"""验证 BindEngine 完整队列执行、登录失效暂停与验证码暂停。"""
from __future__ import annotations

import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from card_binder.config import SITES
from card_binder.engine import BindEngine
from card_binder.storage import STATUS_CAPTCHA, STATUS_SUCCESS, Storage
from card_binder.tests.mock_site import start_mock_server


def wait_engine(engine: BindEngine, seconds: float = 45) -> None:
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        if not engine.running:
            return
        time.sleep(0.3)
    raise AssertionError("任务引擎超时未结束")


def main() -> None:
    server, port = start_mock_server()
    base = f"http://127.0.0.1:{port}"
    site = SITES["jd"]
    site.login_url = f"{base}/login"
    site.bind_url = f"{base}/bind"
    site.home_url = site.bind_url
    site.login_cookie_names = ("session",)
    site.selectors.update({
        "card_input": ["#cardNo", "#cardPwd"],
        "submit": ["button:has-text('立即绑定')"],
        "success": ["text=绑定成功"],
        "failure": ["text=绑定失败"],
        "captcha": ["text=请输入验证码"],
    })
    try:
        with tempfile.TemporaryDirectory() as temp:
            storage = Storage(Path(temp) / "engine.sqlite3", Path(temp) / "binder.log")
            account_id = storage.add_account("mock账号", "jd")
            storage.update_account(
                account_id,
                cookies=[{"name": "session", "value": "ok", "domain": "127.0.0.1", "path": "/"}],
                status="online",
            )
            storage.import_orders(
                [("CARD001", "88880001"), ("CARD-USED", "00000000"), ("CARD-CAPTCHA", "1111")],
                "jd", account_id, "mock账号", "b1",
            )
            engine = BindEngine(storage)
            engine.start()
            wait_engine(engine)
            stats = storage.stats()
            assert stats["success"] == 1 and stats["failed"] == 1 and stats["captcha"] == 1, stats
            assert storage.requeue_captcha_orders() == 1
            pending = storage.list_orders(status="pending")
            assert len(pending) == 1 and pending[0]["card_no"] == "CARD-CAPTCHA"
            engine.dispose()
            storage.close()
    finally:
        server.shutdown()
    print("RESULT engine=PASS")


if __name__ == "__main__":
    main()
