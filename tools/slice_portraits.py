"""Cut the studio backdrop off the 1024x1024 bust portraits."""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from slice_actor_sheets import cut_background  # noqa: E402

JOBS = [
    ("guanyu", "TapNow_1796311931739_image_1.jpg"),
    ("guanyu_alt", "TapNow_1796311926916_image_1.jpg"),
    ("zhangfei", "TapNow_1796312083021_image_1.jpg"),
    ("zhugeliang", "TapNow_1796312086703_image_1.jpg"),
    ("elder_general", "TapNow_1796312091030_image_1.jpg"),
    ("zhangjiao", "TapNow_1796312092147_image_1.jpg"),
    ("huangzhong", "TapNow_1796312093906_image_1.jpg"),
    ("zhaoyun", "TapNow_1796312095603_image_1.jpg"),
    ("yanliang_wenchou", "TapNow_1796312099262_image_1.jpg"),
    ("menghuo_zhurong", "TapNow_1796312099477_image_1.jpg"),
    ("lvbu", "TapNow_1796312100805_image_1.jpg"),
    ("zhouyu", "TapNow_1796312105415_image_1.jpg"),
    ("zuoci", "TapNow_1796312106744_image_1.jpg"),
    ("simayi", "TapNow_1796312115400_image_1.jpg"),
]

SOURCE_DIR = Path("assets/concept_v2/tapnow_all")
OUTPUT_DIR = Path("assets/portraits")
TARGET_HEIGHT = 512


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, filename in JOBS:
        source = SOURCE_DIR / filename
        if not source.exists():
            print(f"skip missing {filename}")
            continue
        cut = cut_background(Image.open(source), 4.0, min_luminance=55.0)
        bbox = cut.getchannel("A").getbbox()
        if bbox is None:
            print(f"empty {name}")
            continue
        cut = cut.crop(bbox)
        scale = TARGET_HEIGHT / float(cut.height)
        cut = cut.resize(
            (max(int(round(cut.width * scale)), 1), TARGET_HEIGHT), Image.LANCZOS
        )
        cut.save(OUTPUT_DIR / f"{name}.png")
        print(f"{name}: {cut.width}x{cut.height}")


if __name__ == "__main__":
    main()
