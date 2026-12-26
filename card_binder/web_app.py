"""本地 Web 界面服务：启动与绑卡宝相似的桌面后台界面。"""
from __future__ import annotations

import base64
import json
import mimetypes
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import uuid
import webbrowser
from datetime import date
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import parse_qs, urlparse

from .browser_tools import cookies_signed_in
from .config import APP_DIR, DATA_DIR, SITES, find_browser
from .engine import BindEngine
from .importer import load_cards_from_file, parse_text_cards
from .storage import STATUS_CAPTCHA, STATUS_FAILED, STATUS_SUCCESS, Storage


WEB_DIR = APP_DIR / "web"
EXPORT_DIR = DATA_DIR / "exports"
SITE_CONFIG_PATH = DATA_DIR / "site_config.json"
SELECTOR_GROUPS = ("logged_in", "card_input", "submit", "success", "failure", "captcha")


def _mask_secret(value: str) -> str:
    if not value:
        return "—"
    if len(value) <= 4:
        return "****"
    return value[:4] + "****"


def _mask_card_number(value: str) -> str:
    compact = "".join(str(value or "").split())
    if not compact:
        return "—"
    if len(compact) <= 8:
        return compact
    return compact[:4] + " **** " + compact[-4:]


def _load_site_overrides() -> None:
    if not SITE_CONFIG_PATH.is_file():
        return
    try:
        data = json.loads(SITE_CONFIG_PATH.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return
    for key, override in data.items():
        site = SITES.get(key)
        if site is None or not isinstance(override, dict):
            continue
        if "login_url" in override:
            site.login_url = str(override["login_url"] or "")
        if "bind_url" in override:
            site.bind_url = str(override["bind_url"] or "")
            site.home_url = site.bind_url
        if "login_cookie_names" in override:
            site.login_cookie_names = tuple(str(item) for item in override["login_cookie_names"] if str(item))
        selectors = override.get("selectors")
        if isinstance(selectors, dict):
            for group in SELECTOR_GROUPS:
                value = selectors.get(group)
                if isinstance(value, list):
                    site.selectors[group] = [str(item) for item in value if str(item)]


def _save_site_overrides() -> None:
    payload: dict[str, Any] = {}
    for key, site in SITES.items():
        payload[key] = {
            "login_url": site.login_url,
            "bind_url": site.bind_url,
            "login_cookie_names": list(site.login_cookie_names),
            "selectors": {group: site.selectors.get(group, []) for group in SELECTOR_GROUPS},
        }
    SITE_CONFIG_PATH.parent.mkdir(parents=True, exist_ok=True)
    SITE_CONFIG_PATH.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")


class BinderService:
    def __init__(self) -> None:
        DATA_DIR.mkdir(parents=True, exist_ok=True)
        _load_site_overrides()
        self.storage = Storage()
        self.engine = BindEngine(self.storage)

    def snapshot(self) -> dict[str, Any]:
        accounts = [
            {
                "id": account["id"],
                "name": account["name"],
                "site": account["site"],
                "site_name": SITES.get(account["site"], SITES["jd"]).name,
                "status": account["status"],
                "last_checked": account["last_checked"] or "—",
                "cookie_count": len(account.get("cookies") or []),
            }
            for account in self.storage.list_accounts()
        ]
        raw_orders = self.storage.list_orders(limit=1000)
        orders = [
            {
                "id": order["id"],
                "batch_id": order["batch_id"] or "—",
                "account_id": order["account_id"],
                "account_name": order["account_name"] or "—",
                "site": order["site"],
                "site_name": SITES.get(order["site"], SITES["jd"]).name,
                "card_no": _mask_card_number(order["card_no"]),
                "card_pwd": _mask_secret(order["card_pwd"]),
                "status": order["status"],
                "message": order["message"] or "",
                "attempts": order["attempts"],
                "created_at": order["created_at"],
                "updated_at": order["updated_at"],
            }
            for order in raw_orders
        ]
        stats = self.storage.stats()
        today_prefix = date.today().isoformat()
        today_success = sum(
            1 for order in raw_orders
            if order["status"] == STATUS_SUCCESS and order["updated_at"].startswith(today_prefix)
        )
        today_failed = sum(
            1 for order in raw_orders
            if order["status"] in (STATUS_FAILED, STATUS_CAPTCHA) and order["updated_at"].startswith(today_prefix)
        )
        browser_path = find_browser()
        return {
            "accounts": accounts,
            "orders": orders,
            "stats": stats,
            "today": {"success": today_success, "failed": today_failed},
            "logs": self.storage.recent_logs(limit=160),
            "engine": {
                "running": self.engine.running,
                "status": self.engine.status_text,
                "headless": self.engine.headless,
            },
            "sites": [
                {"key": key, "name": site.name, "bind_url": site.bind_url}
                for key, site in SITES.items()
            ],
            "browser": Path(browser_path).name if browser_path else "未找到浏览器",
        }

    def create_account(self, payload: dict[str, Any]) -> dict[str, Any]:
        name = str(payload.get("name") or "").strip()
        site = str(payload.get("site") or "jd")
        if not name:
            raise ValueError("请填写账号名")
        if site not in SITES:
            raise ValueError("平台不存在")
        profile_dir = str(DATA_DIR / "profiles" / f"{site}_{int(time.time() * 1000)}_{uuid.uuid4().hex[:4]}")
        account_id = self.storage.add_account(name=name, site=site, profile_dir=profile_dir, status="unknown")
        self.storage.log(f"新增账号 #{account_id} {name}（{SITES[site].name}）")
        return {"ok": True, "id": account_id}

    def login_account(self, payload: dict[str, Any]) -> dict[str, Any]:
        account_id = int(payload.get("id") or 0)
        account = self.storage.get_account(account_id)
        if account is None:
            raise ValueError("账号不存在")
        self.engine.login_account(account_id)
        return {"ok": True}

    def delete_account(self, payload: dict[str, Any]) -> dict[str, Any]:
        account_id = int(payload.get("id") or 0)
        account = self.storage.get_account(account_id)
        if account is None:
            raise ValueError("账号不存在")
        if self.engine.running:
            raise ValueError("绑卡任务运行中，请先停止任务")
        self.storage.delete_account(account_id)
        self.storage.log(f"删除账号 #{account_id} {account['name']}")
        return {"ok": True}

    def refresh_account(self, payload: dict[str, Any]) -> dict[str, Any]:
        account_id = int(payload.get("id") or 0)
        account = self.storage.get_account(account_id)
        if account is None:
            raise ValueError("账号不存在")
        site = SITES.get(account["site"], SITES["jd"])
        online = cookies_signed_in(account.get("cookies") or [], site)
        status = "online" if online else "logged_out"
        self.storage.update_account(account_id, status=status)
        self.storage.log(f"账号 {account['name']} 登录态检测：{status}")
        return {"ok": True, "status": status}

    def queue_text(self, payload: dict[str, Any]) -> dict[str, Any]:
        account, site = self._resolve_account(payload)
        cards = parse_text_cards(str(payload.get("text") or ""))
        if not cards:
            raise ValueError("没有识别到卡密，请每行输入一张卡密")
        return self._import_cards(account, site, cards)

    def queue_file(self, payload: dict[str, Any]) -> dict[str, Any]:
        account, site = self._resolve_account(payload)
        filename = str(payload.get("filename") or "cards.txt")
        encoded = str(payload.get("content_base64") or "")
        try:
            raw = base64.b64decode(encoded)
        except Exception as error:
            raise ValueError("文件内容读取失败") from error
        suffix = Path(filename).suffix.lower() or ".txt"
        temp_path = Path(tempfile.mkstemp(prefix="binder_cards_", suffix=suffix)[1])
        try:
            temp_path.write_bytes(raw)
            cards = load_cards_from_file(temp_path)
        finally:
            temp_path.unlink(missing_ok=True)
        if not cards:
            raise ValueError("文件里没有识别到卡密")
        return self._import_cards(account, site, cards)

    def _resolve_account(self, payload: dict[str, Any]) -> tuple[dict[str, Any], str]:
        account_id = int(payload.get("account_id") or 0)
        account = self.storage.get_account(account_id)
        if account is None:
            raise ValueError("请先选择操作账号")
        site = str(payload.get("site") or account["site"])
        if account["site"] != site:
            raise ValueError(f"当前账号属于 {SITES.get(account['site'], SITES['jd']).name}")
        return account, site

    def _import_cards(self, account: dict[str, Any], site: str, cards: list[tuple[str, str]]) -> dict[str, Any]:
        batch_id = uuid.uuid4().hex[:8]
        count = self.storage.import_orders(cards, site, account["id"], account["name"], batch_id)
        self.storage.log(f"导入 {count} 张卡密，操作账号：{account['name']}，批次 {batch_id}")
        return {"ok": True, "count": count, "batch_id": batch_id}

    def start_bind(self) -> dict[str, Any]:
        if self.engine.running:
            return {"ok": True, "message": "任务已在运行"}
        if self.storage.stats()["pending"] <= 0:
            raise ValueError("队列为空，请先导入卡密")
        self.engine.start()
        self.storage.log("开始执行绑卡队列（后台无窗口）")
        return {"ok": True}

    def stop_bind(self) -> dict[str, Any]:
        self.engine.stop()
        return {"ok": True}

    def retry_orders(self) -> dict[str, Any]:
        count = self.storage.reset_failed_orders()
        self.storage.log(f"已将 {count} 条失败/待验证任务重新加入队列")
        return {"ok": True, "count": count}

    def clear_orders(self, payload: dict[str, Any]) -> dict[str, Any]:
        if self.engine.running:
            raise ValueError("任务运行中，请先停止任务")
        status = payload.get("status")
        count = self.storage.clear_orders(str(status) if status else None)
        self.storage.log(f"清空绑卡记录 {count} 条")
        return {"ok": True, "count": count}

    def site_config(self, key: str) -> dict[str, Any]:
        site = SITES.get(key)
        if site is None:
            raise ValueError("平台不存在")
        return {
            "key": key,
            "name": site.name,
            "login_url": site.login_url,
            "bind_url": site.bind_url,
            "login_cookie_names": list(site.login_cookie_names),
            "selectors": {group: site.selectors.get(group, []) for group in SELECTOR_GROUPS},
        }

    def update_site(self, payload: dict[str, Any]) -> dict[str, Any]:
        key = str(payload.get("key") or "")
        site = SITES.get(key)
        if site is None:
            raise ValueError("平台不存在")
        if "login_url" in payload:
            site.login_url = str(payload.get("login_url") or "").strip()
        if "bind_url" in payload:
            site.bind_url = str(payload.get("bind_url") or "").strip()
            site.home_url = site.bind_url
        if "login_cookie_names" in payload:
            raw_names = payload.get("login_cookie_names") or []
            if isinstance(raw_names, str):
                raw_names = raw_names.split(",")
            site.login_cookie_names = tuple(str(item).strip() for item in raw_names if str(item).strip())
        selectors = payload.get("selectors")
        if isinstance(selectors, dict):
            for group in SELECTOR_GROUPS:
                if group in selectors:
                    raw = selectors[group]
                    if isinstance(raw, str):
                        raw = [line.strip() for line in raw.splitlines() if line.strip()]
                    site.selectors[group] = [str(item).strip() for item in raw if str(item).strip()]
        _save_site_overrides()
        self.storage.log(f"更新平台配置：{site.name}")
        return {"ok": True}

    def export_file(self, fmt: str) -> tuple[str, str, bytes]:
        if fmt not in ("csv", "xlsx"):
            raise ValueError("不支持的导出格式")
        EXPORT_DIR.mkdir(parents=True, exist_ok=True)
        stamp = time.strftime("%Y%m%d_%H%M%S")
        target = EXPORT_DIR / f"绑卡结果_{stamp}.{fmt}"
        if fmt == "csv":
            self.storage.export_orders_csv(target)
            content_type = "text/csv; charset=utf-8"
        else:
            self.storage.export_orders_excel(target)
            content_type = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        return target.name, content_type, target.read_bytes()

    def shutdown(self) -> None:
        self.engine.dispose()
        self.storage.close()


class BinderHandler(BaseHTTPRequestHandler):
    server_version = "BinderUI/1.0"

    def log_message(self, format: str, *args: Any) -> None:
        return

    @property
    def service(self) -> BinderService:
        return self.server.service  # type: ignore[attr-defined]

    def _send_bytes(self, body: bytes, content_type: str, status: int = 200, headers: dict[str, str] | None = None) -> None:
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        for key, value in (headers or {}).items():
            self.send_header(key, value)
        self.end_headers()
        self.wfile.write(body)

    def _send_json(self, payload: Any, status: int = 200) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self._send_bytes(body, "application/json; charset=utf-8", status)

    def _read_json(self) -> dict[str, Any]:
        length = int(self.headers.get("Content-Length") or 0)
        if length <= 0:
            return {}
        raw = self.rfile.read(length)
        if not raw:
            return {}
        try:
            data = json.loads(raw.decode("utf-8"))
        except ValueError as error:
            raise ValueError("请求数据格式错误") from error
        return data if isinstance(data, dict) else {}

    def _serve_static(self, path: str) -> None:
        relative = "index.html" if path in ("/", "/index.html") else path.lstrip("/")
        if relative.startswith("static/"):
            relative = relative[len("static/"):]
        candidate = (WEB_DIR / relative).resolve()
        try:
            candidate.relative_to(WEB_DIR.resolve())
        except ValueError:
            self._send_json({"ok": False, "error": "禁止访问"}, 403)
            return
        if not candidate.is_file():
            self._send_json({"ok": False, "error": "文件不存在"}, 404)
            return
        content_type = mimetypes.guess_type(candidate.name)[0] or "application/octet-stream"
        if candidate.suffix in (".html", ".css", ".js"):
            content_type += "; charset=utf-8"
        self._send_bytes(candidate.read_bytes(), content_type)

    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        path = parsed.path
        query = parse_qs(parsed.query)
        try:
            if path == "/api/state":
                self._send_json(self.service.snapshot())
                return
            if path == "/api/export":
                fmt = (query.get("format") or ["csv"])[0]
                filename, content_type, body = self.service.export_file(fmt)
                from urllib.parse import quote

                headers = {
                    "Content-Disposition": f"attachment; filename*=UTF-8''{quote(filename)}",
                }
                self._send_bytes(body, content_type, headers=headers)
                return
            if path == "/api/site-config":
                key = (query.get("key") or ["jd"])[0]
                self._send_json({"ok": True, "config": self.service.site_config(key)})
                return
            if path.startswith("/api/"):
                self._send_json({"ok": False, "error": "接口不存在"}, 404)
                return
            self._serve_static(path)
        except Exception as error:
            self._send_json({"ok": False, "error": str(error)}, 400)

    def do_POST(self) -> None:
        parsed = urlparse(self.path)
        path = parsed.path
        route_name = path.rsplit("/", 1)[-1]
        try:
            payload = self._read_json()
            if path == "/api/accounts":
                result = self.service.create_account(payload)
            elif path == "/api/accounts/login":
                result = self.service.login_account(payload)
            elif path == "/api/accounts/delete":
                result = self.service.delete_account(payload)
            elif path == "/api/accounts/refresh":
                result = self.service.refresh_account(payload)
            elif path == "/api/cards/text":
                result = self.service.queue_text(payload)
            elif path == "/api/cards/file":
                result = self.service.queue_file(payload)
            elif path == "/api/bind/start":
                result = self.service.start_bind()
            elif path == "/api/bind/stop":
                result = self.service.stop_bind()
            elif path == "/api/bind/retry":
                result = self.service.retry_orders()
            elif path == "/api/orders/clear":
                result = self.service.clear_orders(payload)
            elif path == "/api/sites/update":
                result = self.service.update_site(payload)
            else:
                self._send_json({"ok": False, "error": f"未知接口：{route_name}"}, 404)
                return
            self._send_json(result)
        except ValueError as error:
            self._send_json({"ok": False, "error": str(error)}, 400)
        except Exception as error:
            try:
                self.service.storage.log(f"接口异常 {path}：{error}", "ERROR")
            except Exception:
                pass
            self._send_json({"ok": False, "error": str(error)}, 500)


def launch_app_window(url: str) -> subprocess.Popen | None:
    browser = find_browser()
    if not browser:
        return None
    profile = DATA_DIR / f"ui_profile_{os.getpid()}"
    profile.mkdir(parents=True, exist_ok=True)
    args = [
        browser,
        f"--app={url}",
        f"--user-data-dir={profile}",
        "--no-first-run",
        "--no-default-browser-check",
        "--window-size=1380,880",
    ]
    creationflags = getattr(subprocess, "CREATE_NO_WINDOW", 0) if sys.platform == "win32" else 0
    return subprocess.Popen(args, creationflags=creationflags)


def main() -> None:
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    service = BinderService()
    server = ThreadingHTTPServer(("127.0.0.1", 0), BinderHandler)
    server.service = service  # type: ignore[attr-defined]
    port = server.server_address[1]
    url = f"http://127.0.0.1:{port}/"
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    process = launch_app_window(url)
    if process is None:
        print(f"界面地址：{url}")
        webbrowser.open(url)
        try:
            while True:
                time.sleep(1)
        except KeyboardInterrupt:
            pass
    else:
        try:
            process.wait()
        except KeyboardInterrupt:
            process.terminate()
    server.shutdown()
    server.server_close()
    service.shutdown()
    if process is not None:
        shutil.rmtree(DATA_DIR / f"ui_profile_{os.getpid()}", ignore_errors=True)


if __name__ == "__main__":
    main()
