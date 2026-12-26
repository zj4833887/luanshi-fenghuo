"""端到端验证：导入 -> 登录态 -> 成功/失败/验证码 -> 重试 -> 导出。"""
from __future__ import annotations

import os
import sys
import tempfile
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from playwright.sync_api import sync_playwright

from card_binder.browser_tools import (
    cookies_signed_in,
    describe_result,
    inject_cookies,
    read_cookies,
    submit_card,
)
from card_binder.config import SiteConfig, find_browser
from card_binder.importer import load_cards_from_file
from card_binder.storage import STATUS_CAPTCHA, STATUS_FAILED, STATUS_SUCCESS, Storage
from card_binder.tests.mock_site import start_mock_server


MOCK_SITE = SiteConfig(
    key="mock",
    name="模拟站点",
    login_url="",
    bind_url="",
    home_url="",
    login_cookie_names=("session",),
    selectors={
        "card_input": ["#cardNo", "#cardPwd"],
        "submit": ["button:has-text('立即绑定')"],
        "success": ["text=绑定成功"],
        "failure": ["text=绑定失败"],
        "captcha": ["text=请输入验证码"],
    },
)


def main() -> None:
    server, port = start_mock_server()
    base = f"http://127.0.0.1:{port}"
    with tempfile.TemporaryDirectory() as temp:
        data_dir = Path(temp)
        storage = Storage(data_dir / "test.sqlite3", data_dir / "binder.log")
        csv_path = data_dir / "cards.csv"
        csv_path.write_text(
            "卡号,卡密\nCARD001,88880001\nCARD-USED,00000000\nCARD-CAPTCHA,1111\n",
            encoding="utf-8-sig",
        )
        cards = load_cards_from_file(csv_path)
        assert cards == [
            ("CARD001", "88880001"),
            ("CARD-USED", "00000000"),
            ("CARD-CAPTCHA", "1111"),
        ], cards

        account_id = storage.add_account("测试账号", "mock", status="unknown")
        storage.import_orders(cards, "mock", account_id, "测试账号", "batch1")

        browser_path = find_browser()
        assert browser_path, "未找到浏览器"
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(executable_path=browser_path, headless=True)
            context = browser.new_context()
            # 未登录状态
            page = context.new_page()
            page.goto(f"{base}/bind")
            assert not cookies_signed_in(read_cookies(context), MOCK_SITE)
            assert "请先登录" in page.locator("body").inner_text()

            # 模拟登录
            page.goto(f"{base}/login")
            page.locator("button").click()
            page.wait_for_load_state("domcontentloaded")
            cookies = read_cookies(context)
            assert cookies_signed_in(cookies, MOCK_SITE), cookies
            storage.update_account(account_id, cookies=cookies, status="online")

            # 新上下文注入 Cookie，模拟保存后恢复登录态
            context.close()
            context = browser.new_context()
            inject_cookies(context, storage.get_account(account_id)["cookies"])
            page = context.new_page()

            results = []
            for order in storage.list_orders(limit=100)[::-1]:
                page.goto(f"{base}/bind")
                submit_card(page, MOCK_SITE, order["card_no"], order["card_pwd"])
                status, message = describe_result(page, MOCK_SITE)
                storage.finish_order(order["id"], status, message)
                results.append(status)
            assert results == [STATUS_SUCCESS, STATUS_FAILED, STATUS_CAPTCHA], results

            context.close()
            browser.close()

        # 重试待验证
        assert storage.requeue_captcha_orders() == 1
        stats = storage.stats()
        assert stats["success"] == 1 and stats["failed"] == 1 and stats["pending"] == 1 and stats["captcha"] == 0, stats
        exported = data_dir / "result.xlsx"
        assert storage.export_orders_excel(exported) == 3
        assert exported.exists()
        storage.close()
    server.shutdown()
    print("RESULT total=4 failed=0")


if __name__ == "__main__":
    main()
