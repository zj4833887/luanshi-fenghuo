"""卡号/卡密批量导入：CSV、Excel、TXT，自动识别常见列名。"""
from __future__ import annotations

import csv
from pathlib import Path


NO_KEYS = ("card_no", "cardno", "card", "卡号", "卡密号", "账号", "编号")
PWD_KEYS = ("card_pwd", "cardpwd", "pwd", "password", "卡密", "密码", "兑换码")


def _pick(row: dict, keys: tuple[str, ...]) -> str:
    lowered = {str(key).strip().lower(): value for key, value in row.items() if key is not None}
    for candidate in keys:
        value = lowered.get(candidate)
        if value is not None and str(value).strip():
            return str(value).strip()
    for key, value in lowered.items():
        if any(candidate in key for candidate in keys):
            if value is not None and str(value).strip():
                return str(value).strip()
    return ""


def parse_text_cards(text: str) -> list[tuple[str, str]]:
    cards: list[tuple[str, str]] = []
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        parts = [part.strip() for part in line.replace("\t", ",").split(",") if part.strip()]
        if len(parts) >= 2:
            cards.append((parts[0], ",".join(parts[1:])))
        else:
            cards.append(("", line))
    return cards


def load_cards_from_file(path: Path | str) -> list[tuple[str, str]]:
    file_path = Path(path)
    suffix = file_path.suffix.lower()
    if suffix in (".txt", ".csv", ".tsv"):
        delimiter = "\t" if suffix == ".tsv" else ","
        with file_path.open("r", encoding="utf-8-sig", errors="replace", newline="") as handle:
            full_text = handle.read()
            if suffix == ".csv":
                sample = full_text[:4096]
                try:
                    dialect = csv.Sniffer().sniff(sample, delimiters=",;\t|")
                    delimiter = dialect.delimiter
                except csv.Error:
                    delimiter = ","
            if suffix == ".txt":
                lines = [line.strip() for line in full_text.splitlines() if line.strip()]
                if lines and all("," not in line and "\t" not in line for line in lines):
                    return [("", line.replace(" ", "")) for line in lines]
            reader = csv.reader(full_text.splitlines(), delimiter=delimiter)
            rows = list(reader)
        if not rows:
            return []
        header = [cell.strip().lower() for cell in rows[0]]
        has_header = any(
            any(key in cell for key in NO_KEYS + PWD_KEYS) for cell in header
        )
        cards: list[tuple[str, str]] = []
        if has_header:
            for row in rows[1:]:
                mapping = dict(zip(header, row))
                card_pwd = _pick(mapping, PWD_KEYS)
                card_no = _pick(mapping, NO_KEYS)
                if card_pwd:
                    cards.append((card_no, card_pwd))
        else:
            for row in rows:
                cells = [cell.strip() for cell in row if cell and cell.strip()]
                if len(cells) >= 2:
                    cards.append((cells[0], "".join(cells[1:])))
                elif len(cells) == 1:
                    cards.append(("", cells[0]))
        return cards

    if suffix in (".xlsx", ".xlsm", ".xls"):
        import pandas as pd

        frame = pd.read_excel(file_path, dtype=str).fillna("")
        cards = []
        for _, row in frame.iterrows():
            mapping = {str(key): value for key, value in row.items()}
            card_pwd = _pick(mapping, PWD_KEYS)
            card_no = _pick(mapping, NO_KEYS)
            if card_pwd:
                cards.append((card_no, card_pwd))
            else:
                cells = [str(value).strip() for value in row.values if str(value).strip()]
                if len(cells) >= 2:
                    cards.append((cells[0], "".join(cells[1:])))
        return cards

    raise ValueError(f"不支持的文件格式：{file_path.suffix}")
