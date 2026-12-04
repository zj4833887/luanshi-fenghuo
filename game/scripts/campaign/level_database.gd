extends RefCounted

const LEVELS := {
    "chapter1": {
        "name": "黄巾之乱",
        "layers": [
            [
                {"id": "c1_camp", "name": "黄巾营地", "type": "battle", "difficulty": 1, "objective": "survive"},
                {"id": "c1_village", "name": "颍川", "type": "battle", "difficulty": 1, "objective": "defend"}
            ],
            [
                {"id": "c1_camp_b", "name": "黄巾营地深处", "type": "battle", "difficulty": 2, "objective": "survive"},
                {"id": "c1_event", "name": "废弃祭坛", "type": "event", "difficulty": 1},
                {"id": "c1_rest", "name": "休整营", "type": "rest", "difficulty": 0}
            ],
            [
                {"id": "c1_boss", "name": "广宗", "type": "boss", "difficulty": 3, "objective": "boss"},
                {"id": "c1_altar", "name": "血祭祭坛", "type": "curse_altar", "difficulty": 0, "objective": "altar"}
            ]
        ]
    },
    "chapter2": {
        "name": "讨伐董卓",
        "layers": [
            [{"id": "c2_hulao", "name": "虎牢关", "type": "battle", "difficulty": 2, "objective": "kill_general"}],
            [
                {"id": "c2_luoyang", "name": "洛阳焚城", "type": "battle", "difficulty": 2, "objective": "escort"},
                {"id": "c2_altar", "name": "血祭祭坛", "type": "curse_altar", "difficulty": 0, "objective": "altar"}
            ],
            [{"id": "c2_boss", "name": "吕布", "type": "boss", "difficulty": 4, "objective": "boss"}]
        ]
    },
    "chapter3": {
        "name": "官渡之战",
        "layers": [
            [{"id": "c3_wuchao", "name": "乌巢粮仓", "type": "battle", "difficulty": 3, "objective": "burn_granary"}],
            [{"id": "c3_banner", "name": "官渡营寨", "type": "battle", "difficulty": 2, "objective": "capture_flag"}],
            [{"id": "c3_boss", "name": "颜良文丑", "type": "boss", "difficulty": 5, "objective": "boss"}]
        ]
    },
    "chapter4": {
        "name": "赤壁之战",
        "layers": [
            [{"id": "c4_water", "name": "长江水寨", "type": "battle", "difficulty": 4, "objective": "defend"}],
            [{"id": "c4_fire_ship", "name": "火船", "type": "battle", "difficulty": 4, "objective": "escape"}],
            [{"id": "c4_boss", "name": "周瑜", "type": "boss", "difficulty": 6}]
        ]
    },
    "chapter5": {
        "name": "入蜀北伐",
        "layers": [
            [{"id": "c5_jiange", "name": "剑阁", "type": "battle", "difficulty": 5, "objective": "kill_general"}],
            [{"id": "c5_jieting", "name": "街亭", "type": "event", "difficulty": 4}],
            [{"id": "c5_wuzhangyuan", "name": "五丈原", "type": "battle", "difficulty": 5, "objective": "capture_flag"}],
            [{"id": "c5_boss", "name": "司马懿", "type": "boss", "difficulty": 7}]
        ]
    },
    "hidden_nazhong": {
        "name": "南蛮之地",
        "layers": [
            [{"id": "n1_poison", "name": "毒瘴林", "type": "battle", "difficulty": 5, "objective": "survive"}],
            [{"id": "n1_boss", "name": "孟获与祝融", "type": "boss", "difficulty": 7}]
        ]
    },
    "hidden_beimang": {
        "name": "北邙山",
        "layers": [
            [{"id": "b1_mix", "name": "精英混战", "type": "battle", "difficulty": 6, "objective": "kill_general"}],
            [{"id": "b1_boss", "name": "左慈", "type": "boss", "difficulty": 8}]
        ]
    }
}

static func get_chapter(chapter_id: String) -> Dictionary:
    return LEVELS.get(chapter_id, {})

static func get_chapter_ids() -> Array:
    return LEVELS.keys()
