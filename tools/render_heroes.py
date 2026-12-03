import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "characters"
HEROES = ["guanyu", "zhaoyun", "zhangfei", "huangzhong", "zhugeliang", "huaxiong"]
PAGE = (ROOT / "tools" / "render_heroes.html").as_uri()


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    with sync_playwright() as p:
        browser = p.chromium.launch(
            executable_path=r"C:\Users\18406\AppData\Local\ms-playwright\chromium-1247\chrome-win64\chrome.exe"
        )
        page = browser.new_page(viewport={"width": 560, "height": 940})
        for hero in HEROES:
            page.goto(f"{PAGE}?hero={hero}")
            page.wait_for_timeout(120)
            target = page.locator("#stage")
            target.screenshot(path=str(OUT_DIR / f"{hero}.png"), omit_background=True)
            print(f"rendered {hero}")
        browser.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
