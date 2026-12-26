"""绑卡助手桌面界面：账号管理、批量导入、任务控制、结果与日志。"""
from __future__ import annotations

import queue
import threading
import time
import tkinter as tk
from tkinter import filedialog, messagebox, simpledialog, ttk
from typing import Any

from .config import DATA_DIR, PROFILE_DIR, SITES, find_browser
from .engine import BindEngine
from .importer import load_cards_from_file, parse_text_cards
from .storage import Storage


STATUS_LABELS = {
    "pending": "待处理",
    "running": "处理中",
    "success": "成功",
    "failed": "失败",
    "captcha": "待验证",
    "skipped": "已跳过",
}


class App:
    def __init__(self, root: tk.Tk, storage: Storage) -> None:
        self.root = root
        self.storage = storage
        self.engine = BindEngine(storage)
        self.engine.on_event = self._push_event
        self.events: queue.Queue[str] = queue.Queue()
        self.site_var = tk.StringVar(value=SITES["jd"].name)
        self.card_text = tk.StringVar()
        self.status_var = tk.StringVar(value="空闲")
        self.stats_var = tk.StringVar(value="共 0 | 成功 0 | 失败 0 | 待处理 0 | 待验证 0")
        self.account_rows: dict[str, int] = {}
        self.order_rows: dict[str, int] = {}
        self._last_refresh = 0.0
        self._build_ui()
        self.root.protocol("WM_DELETE_WINDOW", self._on_close)
        self.refresh_all()
        self._poll_events()

    def _push_event(self, message: str) -> None:
        self.events.put(message)

    def _poll_events(self) -> None:
        try:
            while True:
                message = self.events.get_nowait()
                self._append_log(message)
        except queue.Empty:
            pass
        now = time.monotonic()
        if now - self._last_refresh >= 1.0:
            self._last_refresh = now
            self._refresh_accounts()
            self._refresh_orders()
        self.status_var.set(self.engine.status_text)
        self.root.after(300, self._poll_events)

    def _append_log(self, message: str) -> None:
        self.log_text.configure(state="normal")
        self.log_text.insert("end", message + "\n")
        self.log_text.see("end")
        self.log_text.configure(state="disabled")

    def _build_ui(self) -> None:
        self.root.title("自动绑卡助手")
        self.root.geometry("1120x760")
        self.root.minsize(960, 660)
        self.root.deiconify()
        self.root.lift()
        self.root.attributes("-topmost", True)
        self.root.after(600, lambda: self.root.attributes("-topmost", False))

        style = ttk.Style()
        if "clam" in style.theme_names():
            style.theme_use("clam")
        style.configure("Header.TLabel", font=("Microsoft YaHei UI", 14, "bold"))
        style.configure("Section.TLabelframe.Label", font=("Microsoft YaHei UI", 10, "bold"))

        top = ttk.Frame(self.root, padding=(12, 10, 12, 6))
        top.pack(fill="x")
        ttk.Label(top, text="自动绑卡助手", style="Header.TLabel").pack(side="left")
        browser_path = find_browser()
        browser_label = browser_path.split("\\")[-1] if browser_path else "未找到浏览器"
        ttk.Label(top, text=f"浏览器：{browser_label}").pack(side="right", padx=(0, 12))
        ttk.Label(top, textvariable=self.status_var, foreground="#1e6fd9").pack(side="right", padx=(0, 12))

        bar = ttk.Frame(self.root, padding=(12, 0, 12, 8))
        bar.pack(fill="x")
        ttk.Label(bar, text="平台：").pack(side="left")
        combo = ttk.Combobox(
            bar,
            textvariable=self.site_var,
            values=[site.name for site in SITES.values()],
            state="readonly",
            width=12,
        )
        combo.pack(side="left", padx=(0, 12))
        combo.bind("<<ComboboxSelected>>", lambda _e: self.refresh_all())
        ttk.Button(bar, text="配置站点", command=self.configure_site).pack(side="left", padx=3)
        ttk.Button(bar, text="新增账号", command=self.add_account).pack(side="left", padx=3)
        ttk.Button(bar, text="登录选中账号", command=self.login_selected_account).pack(side="left", padx=3)
        ttk.Button(bar, text="刷新在线状态", command=self.refresh_account_status).pack(side="left", padx=3)
        ttk.Button(bar, text="删除账号", command=self.delete_account).pack(side="left", padx=3)
        ttk.Separator(bar, orient="vertical").pack(side="left", fill="y", padx=10)
        ttk.Button(bar, text="导入卡密", command=self.import_cards).pack(side="left", padx=3)
        ttk.Button(bar, text="开始绑卡", command=self.start_bind).pack(side="left", padx=3)
        ttk.Button(bar, text="停止", command=self.stop_bind).pack(side="left", padx=3)
        ttk.Button(bar, text="重试失败/待验证", command=self.retry_failed).pack(side="left", padx=3)

        main = ttk.Frame(self.root, padding=(12, 0, 12, 12))
        main.pack(fill="both", expand=True)
        main.columnconfigure(0, weight=1)
        main.columnconfigure(1, weight=1)
        main.rowconfigure(0, weight=3)
        main.rowconfigure(1, weight=2)

        account_frame = ttk.LabelFrame(main, text="账号列表（按平台）", style="Section.TLabelframe", padding=6)
        account_frame.grid(row=0, column=0, sticky="nsew", padx=(0, 6), pady=(0, 6))
        self._build_account_tree(account_frame)

        order_frame = ttk.LabelFrame(main, text="绑卡任务与结果", style="Section.TLabelframe", padding=6)
        order_frame.grid(row=0, column=1, sticky="nsew", padx=(6, 0), pady=(0, 6))
        self._build_order_tree(order_frame)

        bottom_left = ttk.LabelFrame(main, text="手动粘贴卡密（每行一张：卡号,卡密 或 仅卡密）", padding=6)
        bottom_left.grid(row=1, column=0, sticky="nsew", padx=(0, 6))
        self.card_entry = tk.Text(bottom_left, height=5, wrap="none")
        self.card_entry.pack(fill="both", expand=True, side="left")
        scroll = ttk.Scrollbar(bottom_left, command=self.card_entry.yview)
        scroll.pack(side="right", fill="y")
        self.card_entry.configure(yscrollcommand=scroll.set)
        ttk.Button(bottom_left, text="加入队列", command=self.add_manual_cards).pack(side="bottom", fill="x", pady=(4, 0))

        bottom_right = ttk.LabelFrame(main, text="运行日志", padding=6)
        bottom_right.grid(row=1, column=1, sticky="nsew", padx=(6, 0))
        self.log_text = tk.Text(bottom_right, height=5, state="disabled", wrap="word")
        self.log_text.pack(fill="both", expand=True, side="left")
        log_scroll = ttk.Scrollbar(bottom_right, command=self.log_text.yview)
        log_scroll.pack(side="right", fill="y")
        self.log_text.configure(yscrollcommand=log_scroll.set)

        footer = ttk.Frame(self.root, padding=(12, 0, 12, 10))
        footer.pack(fill="x")
        ttk.Label(footer, textvariable=self.stats_var).pack(side="left")
        ttk.Button(footer, text="导出 CSV", command=self.export_csv).pack(side="right", padx=3)
        ttk.Button(footer, text="导出 Excel", command=self.export_excel).pack(side="right", padx=3)
        ttk.Button(footer, text="清空结果", command=self.clear_orders).pack(side="right", padx=3)

    def _build_account_tree(self, parent: ttk.LabelFrame) -> None:
        columns = ("id", "name", "site", "status", "last_checked")
        self.account_tree = ttk.Treeview(parent, columns=columns, show="headings", selectmode="extended")
        headings = {"id": "ID", "name": "账号名", "site": "平台", "status": "状态", "last_checked": "最后检查"}
        widths = {"id": 50, "name": 150, "site": 100, "status": 100, "last_checked": 140}
        for key in columns:
            self.account_tree.heading(key, text=headings[key])
            self.account_tree.column(key, width=widths[key], anchor="w")
        scroll = ttk.Scrollbar(parent, command=self.account_tree.yview)
        self.account_tree.configure(yscrollcommand=scroll.set)
        self.account_tree.pack(side="left", fill="both", expand=True)
        scroll.pack(side="right", fill="y")

    def _build_order_tree(self, parent: ttk.LabelFrame) -> None:
        columns = ("id", "account_name", "card_no", "card_pwd", "status", "message", "updated_at")
        self.order_tree = ttk.Treeview(parent, columns=columns, show="headings", selectmode="extended")
        headings = {
            "id": "ID", "account_name": "操作账号", "card_no": "卡号",
            "card_pwd": "卡密", "status": "结果", "message": "说明", "updated_at": "更新时间",
        }
        widths = {"id": 48, "account_name": 100, "card_no": 120, "card_pwd": 140,
                  "status": 72, "message": 210, "updated_at": 130}
        for key in columns:
            self.order_tree.heading(key, text=headings[key])
            self.order_tree.column(key, width=widths[key], anchor="w")
        scroll = ttk.Scrollbar(parent, command=self.order_tree.yview)
        self.order_tree.configure(yscrollcommand=scroll.set)
        self.order_tree.pack(side="left", fill="both", expand=True)
        scroll.pack(side="right", fill="y")

    def current_site_key(self) -> str:
        label = self.site_var.get()
        for key, site in SITES.items():
            if site.name == label:
                return key
        return next(iter(SITES))

    def refresh_all(self) -> None:
        self._refresh_accounts()
        self._refresh_orders()

    def _refresh_accounts(self) -> None:
        selected = set(self.account_tree.selection())
        self.account_tree.delete(*self.account_tree.get_children())
        site = self.current_site_key()
        for account in self.storage.list_accounts(site):
            iid = str(account["id"])
            self.account_tree.insert(
                "", "end", iid=iid,
                values=(iid, account["name"], account["site"], account["status"], account["last_checked"]),
            )
        for iid in selected:
            if self.account_tree.exists(iid):
                self.account_tree.selection_add(iid)

    def _refresh_orders(self) -> None:
        self.order_tree.delete(*self.order_tree.get_children())
        site = self.current_site_key()
        for order in self.storage.list_orders(site=site, limit=500):
            iid = str(order["id"])
            masked = order["card_pwd"][:4] + "***" if len(order["card_pwd"]) > 4 else "***"
            self.order_tree.insert(
                "", "end", iid=iid,
                values=(
                    iid, order["account_name"], order["card_no"], masked,
                    STATUS_LABELS.get(order["status"], order["status"]),
                    order["message"], order["updated_at"],
                ),
            )
        stats = self.storage.stats()
        self.stats_var.set(
            f"共 {stats['total']} | 成功 {stats['success']} | 失败 {stats['failed']} "
            f"| 待处理 {stats['pending']} | 待验证 {stats['captcha']}"
        )

    def selected_account(self) -> dict[str, Any] | None:
        selection = self.account_tree.selection()
        if not selection:
            return None
        return self.storage.get_account(int(selection[0]))

    def add_account(self) -> None:
        site = self.current_site_key()
        name = simpledialog.askstring("新增账号", "给账号起个名字（例如：京东主号）：", parent=self.root)
        if not name or not name.strip():
            return
        profile_dir = str(PROFILE_DIR / f"{site}_{int(__import__('time').time() * 1000)}")
        account_id = self.storage.add_account(
            name=name.strip(), site=site, profile_dir=profile_dir, status="unknown"
        )
        self._append_log(f"已新增账号 #{account_id} {name.strip()}，请点击「登录选中账号」完成登录")
        self.refresh_all()
        if messagebox.askyesno("登录", "是否现在打开浏览器登录这个账号？", parent=self.root):
            self.login_account(account_id)

    def login_selected_account(self) -> None:
        account = self.selected_account()
        if account is None:
            messagebox.showinfo("提示", "请先选中一个账号")
            return
        self.login_account(account["id"])

    def login_account(self, account_id: int) -> None:
        try:
            self.engine.login_account(account_id)
        except Exception as error:
            messagebox.showerror("登录失败", str(error))

    def configure_site(self) -> None:
        key = self.current_site_key()
        site = SITES[key]
        dialog = tk.Toplevel(self.root)
        dialog.title(f"配置 {site.name}")
        dialog.geometry("620x420")
        dialog.transient(self.root)
        fields: dict[str, tk.Entry] = {}
        defaults = {
            "login_url": site.login_url,
            "bind_url": site.bind_url,
            "login_cookie_names": ",".join(site.login_cookie_names),
            "logged_in": ",".join(site.selectors.get("logged_in", [])),
            "card_input": ",".join(site.selectors.get("card_input", [])),
            "submit": ",".join(site.selectors.get("submit", [])),
            "success": ",".join(site.selectors.get("success", [])),
            "failure": ",".join(site.selectors.get("failure", [])),
            "captcha": ",".join(site.selectors.get("captcha", [])),
        }
        for row, (label, value) in enumerate(defaults.items()):
            ttk.Label(dialog, text=label).grid(row=row, column=0, sticky="w", padx=(10, 4), pady=4)
            entry = tk.Entry(dialog, width=72)
            entry.insert(0, value)
            entry.grid(row=row, column=1, sticky="ew", padx=(0, 10), pady=4)
            fields[label] = entry
        dialog.columnconfigure(1, weight=1)

        def save() -> None:
            site.login_url = fields["login_url"].get().strip()
            site.bind_url = fields["bind_url"].get().strip()
            site.home_url = site.bind_url
            cookie_names = [item.strip() for item in fields["login_cookie_names"].get().split(",") if item.strip()]
            site.login_cookie_names = tuple(cookie_names)
            for group in ("logged_in", "card_input", "submit", "success", "failure", "captcha"):
                site.selectors[group] = [
                    item.strip() for item in fields[group].get().split(",") if item.strip()
                ]
            self._append_log(f"已更新 {site.name} 的页面配置")
            dialog.destroy()

        ttk.Button(dialog, text="保存配置", command=save).grid(
            row=len(defaults), column=1, sticky="e", padx=10, pady=10
        )

    def refresh_account_status(self) -> None:
        account = self.selected_account()
        if account is None:
            messagebox.showinfo("提示", "请先选中一个账号")
            return
        site = SITES.get(account["site"])
        if site is None or not site.login_cookie_names:
            return
        from .browser_tools import cookies_signed_in

        status = "online" if cookies_signed_in(account.get("cookies") or [], site) else "logged_out"
        self.storage.update_account(account["id"], status=status)
        self._append_log(f"账号 {account['name']} 状态：{status}")
        self._refresh_accounts()

    def delete_account(self) -> None:
        account = self.selected_account()
        if account is None:
            return
        if messagebox.askyesno("确认", f"删除账号「{account['name']}」？", parent=self.root):
            self.storage.delete_account(account["id"])
            self.refresh_all()

    def _queue_cards(self, cards: list[tuple[str, str]], site: str | None = None) -> bool:
        account = self.selected_account()
        site = site or self.current_site_key()
        if account is None:
            messagebox.showinfo("提示", f"请先在账号列表中选中一个 {SITES[site].name} 账号")
            return False
        if account["site"] != site:
            messagebox.showinfo("提示", f"选中账号属于 {account['site']}，请切换到对应平台再导入")
            return False
        if not cards:
            messagebox.showinfo("提示", "没有识别到可用卡密")
            return False
        batch_id = __import__("uuid").uuid4().hex[:8]
        count = self.storage.import_orders(cards, site, account["id"], account["name"], batch_id)
        self._append_log(f"已导入 {count} 张卡密，操作账号：{account['name']}，批次 {batch_id}")
        self._refresh_orders()
        return True

    def add_manual_cards(self) -> None:
        cards = parse_text_cards(self.card_entry.get("1.0", "end"))
        if self._queue_cards(cards):
            self.card_entry.delete("1.0", "end")

    def import_cards(self) -> None:
        path = filedialog.askopenfilename(
            title="选择卡密文件",
            filetypes=[("卡密文件", "*.csv *.xlsx *.xls *.txt *.tsv"), ("所有文件", "*.*")],
            parent=self.root,
        )
        if not path:
            return
        try:
            cards = load_cards_from_file(path)
            self._queue_cards(cards)
        except Exception as error:
            messagebox.showerror("导入失败", str(error))

    def start_bind(self) -> None:
        if self.engine.running:
            messagebox.showinfo("提示", "绑卡任务正在运行")
            return
        if self.storage.stats()["pending"] == 0:
            text = self.card_entry.get("1.0", "end").strip()
            if text:
                if self._queue_cards(parse_text_cards(text)):
                    self.card_entry.delete("1.0", "end")
        if self.storage.stats()["pending"] == 0:
            messagebox.showinfo(
                "队列为空",
                "还没有待绑卡密。\n\n请先选中账号，把卡密粘贴到下方文本框并点「加入队列」，或点「导入卡密」选择文件。",
            )
            return
        if self.engine.start():
            self._append_log("绑卡任务已启动")

    def stop_bind(self) -> None:
        self.engine.stop()

    def retry_failed(self) -> None:
        count = self.storage.reset_failed_orders()
        self._append_log(f"已将 {count} 条失败/待验证任务重新加入队列")
        self._refresh_orders()

    def export_csv(self) -> None:
        path = filedialog.asksaveasfilename(
            title="导出结果", defaultextension=".csv", filetypes=[("CSV", "*.csv")], parent=self.root
        )
        if path:
            self.storage.export_orders_csv(__import__("pathlib").Path(path))

    def export_excel(self) -> None:
        path = filedialog.asksaveasfilename(
            title="导出结果", defaultextension=".xlsx", filetypes=[("Excel", "*.xlsx")], parent=self.root
        )
        if path:
            try:
                self.storage.export_orders_excel(__import__("pathlib").Path(path))
            except Exception as error:
                messagebox.showerror("导出失败", str(error))

    def clear_orders(self) -> None:
        if messagebox.askyesno("确认", "清空所有绑卡记录？（账号保留）", parent=self.root):
            self.storage.clear_orders()
            self._refresh_orders()

    def _on_close(self) -> None:
        self.engine.dispose()
        self.root.destroy()


def main() -> None:
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    storage = Storage()
    root = tk.Tk()
    try:
        App(root, storage)
    except Exception:
        import traceback

        traceback.print_exc()
        messagebox.showerror("启动失败", traceback.format_exc())
        root.destroy()
        raise
    root.mainloop()


if __name__ == "__main__":
    main()
