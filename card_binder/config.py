"""平台配置与浏览器路径解析。"""
from __future__ import annotations

import os
from dataclasses import dataclass, field
from pathlib import Path


APP_DIR = Path(__file__).resolve().parent
DATA_DIR = Path(os.environ.get("CARD_BINDER_DATA_DIR", APP_DIR / "data"))
DB_PATH = DATA_DIR / "card_binder.sqlite3"
LOG_PATH = DATA_DIR / "binder.log"
PROFILE_DIR = DATA_DIR / "profiles"

BROWSER_CANDIDATES = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
]


@dataclass
class SiteConfig:
    key: str
    name: str
    login_url: str
    bind_url: str
    home_url: str
    login_cookie_names: tuple[str, ...]
    selectors: dict[str, list[str]] = field(default_factory=dict)


SITES: dict[str, SiteConfig] = {
    "jd": SiteConfig(
        key="jd",
        name="京东 E 卡",
        login_url="https://passport.jd.com/new/login.aspx?ReturnUrl=https%3A%2F%2Fmygiftcard.jd.com%2Fgiftcard%2FmyGiftCardInit.action",
        bind_url="https://mygiftcard.jd.com/giftcard/myGiftCardInit.action",
        home_url="https://mygiftcard.jd.com/giftcard/myGiftCardInit.action",
        login_cookie_names=("pt_pin", "pt_key"),
        selectors={
            "logged_in": ["text=绑定礼品卡", "text=我的礼品卡", "text=可用余额"],
            "card_input": [
                ".bind-card .bind-form .input-w input",
                ".bind-form .input-w input",
                "input[placeholder*='卡密']", "textarea[placeholder*='卡密']",
                "input[name='cardPwd']", "textarea[name='cardPwd']",
                "#cardPwd", "#cardNo",
                "input[name='cardNo']", ".card-code-input textarea",
            ],
            "submit": [
                ".bind-card .bind-form .e-btn.red",
                ".bind-form .e-btn.red",
                "div.e-btn.red:has-text('立即绑定')",
                "button:has-text('立即绑定')", "a:has-text('立即绑定')",
                "input[value='立即绑定']", "button[type='submit']",
            ],
            "success": ["text=绑定成功", "text=兑换成功", ".bind-success", ".success"],
            "failure": [
                ".bind-card .error-msg", "text=卡密错误", "text=无效",
                "text=已使用", "text=失败", ".bind-error",
            ],
            "captcha": [
                "text=请按照图中轨迹绘制", "text=安全验证",
                "#captcha", ".jcap", "iframe[src*='captcha']",
            ],
        },
    ),
    "ctrip": SiteConfig(
        key="ctrip",
        name="携程任我行",
        login_url="https://passport.ctrip.com/user/login?backurl=https%3A%2F%2Fcard.ctrip.com%2F",
        bind_url="https://card.ctrip.com/",
        home_url="https://card.ctrip.com/",
        login_cookie_names=("login_uid",),
        selectors={
            "card_input": [
                ".ipt-h.placeholder", "input[placeholder*='卡号']",
                "textarea[placeholder*='卡密']", "input[name='cardNo']",
            ],
            "submit": ["button.btn-primary:has-text('绑定')", "button:has-text('立即绑定')"],
            "success": ["text=绑定成功", ".success"],
            "failure": ["text=失败", "text=无效", ".error"],
            "captcha": ["#captcha", "text=验证"],
        },
    ),
}


def find_browser() -> str | None:
    override = os.environ.get("CARD_BINDER_BROWSER")
    if override and Path(override).is_file():
        return override
    for candidate in BROWSER_CANDIDATES:
        if Path(candidate).is_file():
            return candidate
    local_cache = Path.home() / "AppData" / "Local" / "ms-playwright"
    for exe in sorted(local_cache.glob("chromium-*/chrome-win64/chrome.exe"), reverse=True):
        if exe.is_file():
            return str(exe)
    return None
