extends Node

## 2 = 普通。新档默认应该是标准节奏，而不是「轻松」。
var selected_difficulty: int = 2
var selected_chapter: String = "chapter1"
var selected_character: String = "guanyu"
var run_seed: int = 0
var cycle_count: int = 0
var run_started_at_ms: int = 0

func begin_run(seed_value: int = 0) -> int:
    run_seed = seed_value if seed_value != 0 else int(Time.get_unix_time_from_system())
    cycle_count = 0
    run_started_at_ms = Time.get_ticks_msec()
    return run_seed

func next_cycle() -> int:
    cycle_count += 1
    run_seed = int((run_seed * 1103515245 + 12345 + cycle_count * 7919) & 0x7fffffff)
    return run_seed
