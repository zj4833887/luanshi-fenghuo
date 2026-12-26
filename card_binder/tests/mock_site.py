"""本地模拟礼品卡绑定站，用于端到端验证。"""
from __future__ import annotations

import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse


VALID_CARDS = {"CARD001": "88880001", "CARD002": "88880002", "CARD003": "88880003"}
USED_CARDS = {"CARD-USED"}
CAPTCHA_CARDS = {"CARD-CAPTCHA"}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args) -> None:
        return

    def _send(self, body: str, content_type: str = "text/html; charset=utf-8", cookies: list[str] | None = None) -> None:
        encoded = body.encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(encoded)))
        for cookie in cookies or []:
            self.send_header("Set-Cookie", cookie)
        self.end_headers()
        self.wfile.write(encoded)

    def do_GET(self) -> None:
        if self.path.startswith("/login"):
            self._send(
                """<html><body><h1>模拟登录页</h1>
                <form method="post" action="/login">
                <button type="submit">登录测试账号</button></form></body></html>"""
            )
            return
        signed_in = "session=ok" in self.headers.get("Cookie", "")
        if not signed_in:
            self._send("<html><body><h1>请先登录</h1></body></html>")
            return
        self._send(
            """<html><body><h1>模拟礼品卡绑定</h1>
            <form method="post" action="/bind">
            <input name="cardNo" id="cardNo" placeholder="卡号" />
            <textarea name="cardPwd" id="cardPwd" placeholder="卡密"></textarea>
            <button type="submit">立即绑定</button></form>
            <div id="notice"></div></body></html>"""
        )

    def do_POST(self) -> None:
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length).decode("utf-8")
        if urlparse(self.path).path == "/login":
            self._send(
                "<html><body>登录成功</body></html>",
                cookies=["session=ok; Path=/"],
            )
            return
        fields = parse_qs(body)
        card_no = fields.get("cardNo", [""])[0].strip()
        card_pwd = fields.get("cardPwd", [""])[0].strip()
        if card_no in CAPTCHA_CARDS:
            message = "请输入验证码"
        elif card_no in USED_CARDS or VALID_CARDS.get(card_no) != card_pwd:
            message = "卡密错误或已使用，绑定失败"
        else:
            message = "绑定成功"
        self._send(f"<html><body><div class='notice'>{message}</div></body></html>")


def start_mock_server() -> tuple[ThreadingHTTPServer, int]:
    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = __import__("threading").Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server, server.server_address[1]


if __name__ == "__main__":
    _, port = start_mock_server()
    print(json.dumps({"port": port}))
    __import__("time").sleep(3600)
