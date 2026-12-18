v10 P1 portraits batch (2026-12-18, Strider)
13 files: portrait_<id>.png, 1024x1024 PNG-32 transparent
heroes: guanyu zhaoyun zhangfei huangzhong zhugeliang huaxiong
bosses: zhangjiao lvbu yanliang_wenchou zhouyu simayi menghuo_zhurong zuoci
Source: existing assets/portraits/<id>.png originals (already transparent,
~512px tall, NOT grey JPG as v10 doc said) - fringe cleaned (alpha<16 -> 0),
upscaled to 1024 height, centered on square canvas, bottom-aligned bust crop.
No new painted detail: this is a spec-format re-export, disclosed as such.
Ingest: copy to assets/portraits/ stripping the portrait_ prefix
(code loads res://assets/portraits/<id>.png), keep .import regeneration
to Godot, then run character-select / HUD portrait smoke checks.
No text/logos in art. AI-generated originals, project-owned.
