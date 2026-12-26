"""Playwright 浏览器辅助：自动发现登录状态、保存/注入 Cookie。"""
from __future__ import annotations

import time
from typing import Any, Callable

from playwright.sync_api import BrowserContext, Page

from .config import SiteConfig
from .storage import Storage


def find_first_selector(page: Page, selectors: list[str]):
    for selector in selectors:
        try:
            locator = page.locator(selector)
            if locator.count() > 0 and locator.first.is_visible(timeout=800):
                return locator.first
        except Exception:
            continue
    return None


def has_any_text(page: Page, selectors: list[str]) -> bool:
    for selector in selectors:
        try:
            locator = page.locator(selector)
            if locator.count() > 0 and locator.first.is_visible(timeout=500):
                return True
        except Exception:
            continue
    return False


def visible_overlay_text(page: Page) -> str:
    """读取页面上可见的弹窗/提示文字，帮助识别验证码与结果。"""
    selectors = [
        ".layui-layer", ".layui-layer-content", ".ui-dialog", ".jd-dialog",
        ".dialog", ".modal", ".toast", "[class*='toast']", "[class*='dialog']",
        "[class*='captcha']", "[class*='verify']",
    ]
    fragments = []
    for selector in selectors:
        try:
            for element in page.locator(selector).all()[:5]:
                if element.is_visible(timeout=300):
                    text = element.inner_text(timeout=300).strip()
                    if text and text not in fragments:
                        fragments.append(text[:500])
        except Exception:
            continue
    return "\n".join(fragments)


def read_cookies(context: BrowserContext, domain_hint: str = "") -> list[dict[str, Any]]:
    cookies = context.cookies()
    if domain_hint:
        cookies = [cookie for cookie in cookies if domain_hint in cookie.get("domain", "")]
    return cookies


def cookies_signed_in(
    cookies: list[dict[str, Any]], site: SiteConfig
) -> bool:
    names = {cookie["name"] for cookie in cookies}
    if site.login_cookie_names:
        return all(name in names for name in site.login_cookie_names)
    return has_logged_in_cookie(cookies)


LOGIN_COOKIE_NAMES = {
    "pt_pin", "pt_key", "pin", "thor", "riskFpKey",
    "login_uid", "login_token", "session", "token", "uid", "user_token",
    "access_token", "auth_token", "JSESSIONID", "ASP.NET_SessionId",
}


def has_logged_in_cookie(cookies: list[dict[str, Any]]) -> bool:
    for cookie in cookies:
        name = cookie.get("name", "")
        value = str(cookie.get("value", ""))
        if not value:
            continue
        if name in LOGIN_COOKIE_NAMES:
            return True
        lowered = name.lower()
        if any(word in lowered for word in ("token", "session", "login", "passport", "auth")):
            return True
    return False


def inject_cookies(context: BrowserContext, cookies: list[dict[str, Any]]) -> None:
    cleaned = []
    for cookie in cookies:
        item = {
            "name": cookie["name"],
            "value": cookie["value"],
            "domain": cookie["domain"],
            "path": cookie.get("path", "/"),
            "secure": bool(cookie.get("secure", False)),
            "httpOnly": bool(cookie.get("httpOnly", False)),
            "sameSite": cookie.get("sameSite", "Lax"),
        }
        if "expires" in cookie and cookie["expires"] and cookie["expires"] > 0:
            item["expires"] = cookie["expires"]
        cleaned.append(item)
    if cleaned:
        context.add_cookies(cleaned)


def wait_for_login(
    context: BrowserContext,
    site: SiteConfig,
    stop_event: Any,
    on_detected: Callable[[list[dict[str, Any]]], None],
    timeout_seconds: float = 600,
    poll_seconds: float = 1.5,
) -> bool:
    """在可见浏览器里打开登录页，轮询 Cookie 直到登录成功或用户取消。"""
    page = context.new_page()
    if site.login_url:
        try:
            page.goto(site.login_url, wait_until="domcontentloaded", timeout=30000)
        except Exception:
            pass
    deadline = time.monotonic() + timeout_seconds
    while time.monotonic() < deadline and not stop_event.is_set():
        try:
            cookies = read_cookies(context)
            if cookies_signed_in(cookies, site):
                on_detected(cookies)
                return True
        except Exception:
            pass
        stop_event.wait(poll_seconds)
    return False


def describe_result(page: Page, site: SiteConfig) -> tuple[str, str]:
    """结合页面提示判断成功/失败/验证码，返回 (状态, 说明)。"""
    text = ""
    try:
        text = page.locator("body").inner_text(timeout=2000)[:3000]
    except Exception:
        pass
    overlay = visible_overlay_text(page)
    combined = f"{text}\n{overlay}"
    overlay_failure = False
    if overlay:
        try:
            overlay_failure = has_any_text(page, site.selectors.get("failure", []))
        except Exception:
            overlay_failure = False

    if has_any_text(page, site.selectors.get("captcha", [])):
        return "captcha", "页面出现验证码，需人工处理后重试"

    if overlay_failure or has_any_text(page, site.selectors.get("failure", [])):
        if overlay and any(word in overlay for word in ("填写", "错误", "无效", "已使用", "已绑定", "不存在", "过期", "失败")):
            return "failed", overlay.splitlines()[0][:200]
        for keyword in ("卡密错误", "已使用", "已绑定", "无效", "不存在", "失败", "过期", "请填写"):
            if keyword in combined:
                return "failed", keyword
        return "failed", "页面提示绑卡失败"

    if has_any_text(page, site.selectors.get("success", [])) or overlay and "成功" in overlay:
        return "success", "绑定成功"
    if "绑定成功" in combined or "兑换成功" in combined or "添加成功" in combined:
        return "success", "绑定成功"

    return "failed", "未识别到绑卡结果，请检查页面选择器或账号状态；页面提示：" + (overlay or text[-160:])


def submit_card(page: Page, site: SiteConfig, card_no: str, card_pwd: str) -> None:
    """尽可能把卡号/卡密填入页面中第一个可用的输入框并点击绑定按钮。"""
    selectors = site.selectors.get("card_input", [])
    inputs = []
    for selector in selectors:
        try:
            locator = page.locator(selector)
            for index in range(locator.count()):
                item = locator.nth(index)
                if item.is_visible(timeout=500):
                    inputs.append(item)
        except Exception:
            continue

    if len(inputs) >= 2 and card_no:
        inputs[0].fill(card_no)
        inputs[1].fill(card_pwd)
    elif inputs:
        payload = f"{card_no} {card_pwd}".strip() if card_no else card_pwd
        target = inputs[1] if len(inputs) >= 2 and not card_no else inputs[0]
        target.fill(payload)
    else:
        textarea = page.locator("textarea:visible, input[type='text']:visible")
        if textarea.count() > 0:
            payload = f"{card_no} {card_pwd}".strip() if card_no else card_pwd
            target = textarea.nth(1) if textarea.count() >= 2 and not card_no else textarea.first
            target.fill(payload)
        else:
            raise RuntimeError("未找到卡密输入框，请检查平台选择器")

    submit = find_first_selector(page, site.selectors.get("submit", []))
    if submit is None:
        raise RuntimeError("未找到绑卡提交按钮，请检查平台选择器")
    submit.click()
    page.wait_for_timeout(1800)
