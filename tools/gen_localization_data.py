# -*- coding: utf-8 -*-
"""Generate game/scripts/meta/localization_data.gd from loc_dump.json + authored EN."""
import csv, json, io
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
dump = json.load(open(ROOT / "build" / "verify" / "loc_dump.json", encoding="utf-8"))

LEVEL_EN = {
    "c1_camp": "Yellow Turban Camp", "c1_village": "Yingchuan", "c1_road": "Highway Ambush",
    "c1_camp_b": "Camp Depths", "c1_river": "River Crossing", "c1_supply": "Burn the Grain",
    "c1_event": "Abandoned Altar", "c1_rest": "Rest Camp", "c1_boss": "Guangzong",
    "c1_altar": "Blood Altar",
    "c2_hulao": "Hulao Pass", "c2_gate": "Seize the Pass Gate", "c2_luoyang": "Burning Luoyang",
    "c2_ferry": "Mengjin Ferry", "c2_night": "Night Raid", "c2_altar": "Blood Altar",
    "c2_boss": "Lü Bu",
    "c3_wuchao": "Wuchao Granary", "c3_patrol": "Patrol Skirmish", "c3_banner": "Guandu Camp",
    "c3_night": "Camp Raid", "c3_ambush": "Reed Ambush", "c3_boss": "Yan Liang & Wen Chou",
    "c4_water": "Yangtze River Fort", "c4_fog": "Fogbound River", "c4_fire_ship": "Fire Ships",
    "c4_chain": "Chained Fleet", "c4_last_stand": "Last Stand on the Bank", "c4_boss": "Zhou Yu",
    "c5_jiange": "Jiange Pass", "c5_jieting": "Jieting", "c5_supply": "Raid the Supply Road",
    "c5_camp": "Breakout from Wei Camp", "c5_cliff": "Cliff Plank Road",
    "c5_final": "Last Stand at Mount Qi", "c5_wuzhangyuan": "Wuzhang Plains",
    "c5_boss": "Sima Yi",
    "n1_hunt": "Southern King's Hunting Ground", "n1_poison": "Toxic Miasma Forest",
    "n1_swamp": "The Mire", "n1_boss": "Meng Huo & Zhurong",
    "b1_ghost": "Ghost Fire Corridor", "b1_mix": "Elite Melee",
    "b1_ritual": "Life-Extending Altar", "b1_boss": "Zuo Ci",
}

BOSS_EN = {
    "zhangjiao": ("Zhang Jiao", "General of Heaven"),
    "lvbu": ("Lü Bu", "Flying General"),
    "yanliang": ("Yan Liang", "Top General of Hebei"),
    "wenchou": ("Wen Chou", "Valiant General of Hebei"),
    "yanliang_wenchou": ("Yan Liang & Wen Chou", "Twin Champions of Hebei"),
    "zhouyu": ("Zhou Yu", "Handsome Zhou"),
    "simayi": ("Sima Yi", "Tiger of the Tomb"),
    "menghuo": ("Meng Huo", "King of the South"),
    "zhurong": ("Zhurong", "Queen of the South"),
    "zuoci": ("Zuo Ci", "Master Wujiao"),
}

ENEMY_EN = {
    "enemy": "Yellow Turban Footman", "spearman": "Yellow Turban Spearman",
    "archer": "Yellow Turban Archer", "shieldman": "Blue-Armored Shieldman",
    "warlock": "White-Robed Warlock", "cavalry": "Xiliang Cavalry",
    "catapult": "Thunder Catapult", "rattan": "Rattan-Armored Warrior",
    "beast": "Southern War Beast", "general_enemy": "Enemy General",
    "boss_zhangjiao": "Zhang Jiao",
}
ENEMY_ZH = {
    "enemy": "黄巾步兵", "spearman": "黄巾枪兵", "archer": "黄巾弓兵",
    "shieldman": "青甲盾兵", "warlock": "白衣术士", "cavalry": "西凉骑兵",
    "catapult": "霹雳投石车", "rattan": "藤甲蛮兵", "beast": "南蛮战兽",
    "general_enemy": "敌方将领", "boss_zhangjiao": "张角",
}

# id -> (name, keyword, description, flavor)
ITEM_EN = {
    "G01": ("Sharpened Arrowhead", "Armor Break",
            "Every 3rd hit deals 80% ATK armor-breaking damage.",
            "Ground to a gleam, the arrowhead always finds the seam in the armor."),
    "G02": ("Caltrop Bracers", "Reap",
            "Kills deal 50% ATK damage to enemies within 130.",
            "The spikes on these bracers never retract."),
    "G03": ("Edge Talisman", "Crit",
            "15% chance on hit to deal an extra 100% ATK critical strike.",
            "Once the talisman burns, the blade finds bone on its own."),
    "G04": ("White Tiger's Fury", "Counter",
            "When hurt, strike back at enemies within 170 for 80% ATK damage.",
            "The White Tiger does not guard; it trades."),
    "G05": ("Soul-Binding Bell", "Execute",
            "Every 4th hit deals 180% ATK slashing damage; doubles against targets below 25% HP.",
            "One ring of the bell, and even a famous general should sheathe his blade."),
    "G06": ("Iron-Backed Bowstring", "Charge",
            "Every 4th hit deals 110% ATK armor-piercing damage.",
            "At full draw, armor stops counting as armor."),
    "G07": ("Tiger Tally Fragment", "Command",
            "Casting a skill commands nearby allies, dealing 70% ATK damage to enemies within 190.",
            "Half a tally is enough to muster a suicide squad."),
    "G08": ("Horse-Cleaver Inscription", "Sever",
            "Every 3rd hit deals 220% ATK slashing damage; doubles against targets below 35% HP.",
            "The inscription reads two words: Sever the Edge."),
    "W01": ("Peach Branch", "Rejuvenate", "Kills restore 3% max HP.",
            "Snap a branch of spring, bury an enemy."),
    "W02": ("Medicine Pouch", "Regulate",
            "Every 8s restore 3% max HP; below 35% HP this becomes 6%.",
            "Half a day on the march, and the scent of herbs saves more lives than cooking smoke."),
    "W03": ("Spirit Herb Incense", "Comrades",
            "Casting a skill restores 3% max HP to you and allies within 260.",
            "Once it burns, the whole battle line can smell it."),
    "W04": ("Azure Ox Talisman", "Summon",
            "Every 6th hit summons an azure ox charge, dealing 120% ATK damage around the target.",
            "The talisman hits the dirt, and the horns push up through the soil first."),
    "W05": ("Shennong Cauldron", "Hundred Herbs",
            "Every 12s restore 5% max HP; below 50% HP this becomes 10%.",
            "It is not medicine boiling in the cauldron; it is your next breath."),
    "W06": ("Torn Page of the Green Satchel", "Extend Life", "Kills restore 2% max HP.",
            "Only one line remains on the page: stay alive first."),
    "W07": ("Heart-Knot", "Comrades",
            "Casting a skill restores 4% max HP to you and allies within 300.",
            "Tie the knot twice, so neither of you breaks first."),
    "W08": ("Spring Warmth of the Apricot Grove", "Revival",
            "Every 9s restore 7% max HP; below 55% HP this becomes 14%.",
            "When spring arrives, wounds close on their own."),
    "H01": ("Cold Iron Bead", "Frostbite",
            "25% chance on hit to slow the target by 25% for 2s.",
            "The instant the bead touches skin, even blood slows half a beat."),
    "H02": ("Black Tortoise Scale", "Ice Armor",
            "Every 10s when hurt, release a frost wave slowing enemies within 170 by 40% for 2.5s.",
            "The Black Tortoise does not chase; it only slows those who chase it."),
    "H03": ("Frost-Condensing Arrow", "Seal Meridian",
            "Every 5th hit freezes the target for 1.2s.",
            "Where the arrow lands, even screams freeze over."),
    "H04": ("Blue Wave Pattern", "Tide Surge",
            "Kills send out a wave slowing enemies within 160 by 35% for 2s.",
            "Blood falls into water, and the wave chases for you."),
    "H05": ("Abyssal Cold Bead", "Frostbite",
            "Deals an extra 25% ATK frostbite damage to slowed targets.",
            "The abyss asks no questions; it only takes those who stop moving."),
    "H06": ("Drifting Cloud Sleeve", "Snare",
            "20% chance on hit to slow the target by 20% for 2.5s.",
            "One sweep of the sleeve, and weeds grow under their feet."),
    "H07": ("Mirror Lake Stone", "Reflection",
            "When hurt, gain a shield equal to 8% max HP. Once every 5s.",
            "The lake surface shattered; it was the reflection, not the person."),
    "H08": ("Mystic Ice Mirror", "Ice Prison",
            "18% chance on hit to freeze the target for 1.4s.",
            "What the mirror shows is the enemy, standing still."),
    "F01": ("Prairie Fire Talisman", "Immolate",
            "25% chance on hit to ignite the target for 3s, dealing 25% ATK damage per second.",
            "Fire does not start from the talisman; it starts in the heart."),
    "F02": ("Vermilion Bird Feather", "Burst",
            "Kills explode, dealing 60% ATK damage to enemies within 130.",
            "One feather falls, and the whole squad lights up."),
    "F03": ("Fire Oil Jar", "Sea of Fire",
            "Casting a skill ignites the area within 200, dealing 80% ATK damage and burning for 3s.",
            "Only after the jar shatters does the battlefield start to heat up."),
    "F04": ("Fledgling Phoenix Fan", "Fan the Flames",
            "Casting a skill fans flames outward, dealing 100% ATK damage within 230.",
            "Close the fan, and the wind changes direction."),
    "F05": ("Heaven-Burning Banner", "Spread",
            "When a burning enemy dies, fire spreads within 190, dealing 100% ATK damage and re-igniting.",
            "While the banner stands, the fire never dies."),
    "F06": ("Charred-Tail Zither String", "Scorching String",
            "18% chance on hit to ignite the target for 3s, dealing 55% ATK damage per second.",
            "The string is scorched, and so is the sound."),
    "F07": ("Crimson Flame Token", "Fire Order",
            "Casting a skill ignites the area within 210 for 3s, dealing 75% ATK damage per second.",
            "The order is given, the fire rises, and it must not go out."),
    "F08": ("Zhurong's Blood Feather", "Immolate",
            "Kills deal 170% ATK damage within 200.",
            "One feather falls, and the whole forest lights up."),
    "E01": ("Pottery Shield Shard", "Guard",
            "Every 12s when hurt, gain a barrier equal to 10% max HP.",
            "Pottery cannot stop a blade, but it can hold back one breath."),
    "E02": ("Bedrock Pattern", "Deep Earth", "Max HP +120.",
            "Carved inside the armor, like wearing a mountain."),
    "E03": ("Earth Talisman", "Quake",
            "Every 15s when hurt, quake the ground and slow enemies within 150 by 80% for 0.8s.",
            "The ground sinks, and everyone's feet slow."),
    "E04": ("Tortoise Shell", "Humble Guard",
            "Every 10s gain a barrier equal to 8% max HP.",
            "The tortoise does not race ahead, and so it lives long."),
    "E05": ("City Wall Arts", "Comrades",
            "When hurt, restore 5% max HP to you and allies within 220.",
            "A city is not its walls; it is the people standing on them."),
    "E06": ("Rammed Earth Talisman", "Deep Earth", "Max HP +70.",
            "One layer of earth, one layer of life; the firmer the rammed earth, the longer you stand."),
    "E07": ("Mountain-Calming Seal", "Quake",
            "Every 12s when hurt, quake the ground and slow enemies within 190 by 70% for 1.2s.",
            "The seal drops, and the mountain steadies you."),
    "E08": ("Mountains and Rivers Cauldron", "Humble Guard",
            "Every 8s gain a barrier equal to 12% max HP.",
            "Three legs: one steadies the mountain, one steadies the river."),
    "R01": ("Green Dragon Crescent Blade Shard", "Blade Force",
            "Casting your ultimate adds a ring of blade energy, dealing 150% ATK damage within 260.",
            "Where the blade passes, the green dragon turns on its own."),
    "R02": ("Dragon's Courage Silver Spear Tassel", "Combo",
            "Every 10th hit bursts with spear force, dealing an extra 120% ATK damage.",
            "The tassel is still trembling; you are already at the next rank."),
    "R03": ("Serpent Spear Shard", "Thorns",
            "When hurt, reflect 25% of the damage to enemies within 190.",
            "The spearhead faces forward, but the butt refuses to yield either."),
    "R04": ("Yang Youji's Bowstring", "Piercing Cloud",
            "Casting a skill fires piercing arrows outward, dealing 70% ATK damage within 240.",
            "Before the string sounds, the arrow has already chosen its path."),
    "R05": ("Feather Fan and Silk Headscarf", "Borrowed Wind",
            "Casting a skill borrows the east wind, igniting enemies within 230 for 4s, dealing 60% ATK damage per second.",
            "The wind is borrowed; the fire is repaid."),
    "R06": ("Way of Great Peace", "Yellow Heaven",
            "Casting a skill proclaims the Yellow Heaven, dealing 220% ATK damage within 320.",
            "The Blue Heaven is dead; the Yellow Heaven clears the field for you."),
    "R07": ("Hegemon Halberd", "Breaker",
            "Every 2nd hit deals 300% ATK slashing damage; doubles against targets below 45% HP.",
            "Where the halberd tip sweeps, only one answer remains."),
    "R08": ("Heavenly Book of the Green Satchel", "Raise the Dead",
            "Casting a skill restores 12% max HP to you and allies within 400.",
            "Turn a page, and all the blood on the ground flows back."),
    "C01": ("Bloodthirst Gu", "Blood Debt", "ATK +30; Max HP -150.",
            "The blade licks blood, and the blood licks back."),
    "C02": ("Withered Meridian Needle", "Overdraw", "Skill damage +40; Max HP -120.",
            "The needle enters the withered meridian; the next strike shines like a last flare."),
    "C03": ("Bone-Eroding Jade", "Heavy Step", "ATK +15; Move speed -60.",
            "The jade grows brighter; your legs grow heavier."),
    "C04": ("Soul-Binding Chain", "Hinder", "ATK +25; Basic attack interval +0.08s.",
            "What is chained is not your soul, but the hand that draws your blade."),
    "C05": ("Blood Sacrifice Incense", "Offer Life", "ATK +50; lose 100 HP immediately when picked up.",
            "Light three sticks; the first burns you."),
    "T01": ("Fire Stratagem Talisman", "Fire Stratagem",
            "Active: set fire ahead, dealing area damage; 18s cooldown.",
            "There are no soldiers in the pouch, only a fire."),
    "T02": ("Swift March Talisman", "Swift March",
            "Active: dash in the facing direction; 14s cooldown.",
            "When you cannot win, your legs are a weapon too."),
    "T03": ("Rejuvenation Talisman", "Rejuvenation",
            "Active: immediately restore 180 HP; 22s cooldown.",
            "Spring is packed in a cloth bag, let out only when needed."),
}

PASSIVE_EN = {
    "guanyu": ("Martial Saint", "Hits and damage taken build Martial Saint stacks. Each stack raises crit chance; at full stacks your blade adds bonus damage."),
    "zhaoyun": ("Dragon's Valor", "Below 40% HP you enter Dragon's Valor, gaining dodge and movement speed."),
    "zhangfei": ("Yan's Man", "Taking damage builds rage proportionally; the lower your HP, the faster it builds."),
    "huangzhong": ("Old but Vigorous", "The farther the target, the higher the arrow damage; long-range hits build extra Bow Intent."),
    "zhugeliang": ("Star Gazing", "Reading the stars shortens all active skill cooldowns and briefly speeds you up after casting."),
    "huaxiong": ("Xiliang Iron Cavalry", "Heavy blade hits tear armor, increasing damage the target takes afterward."),
}

# dialogue trigger -> list of (speaker_en, text_en), in CSV order
DIALOGUE_EN = {
    "chapter1_intro": [
        ("Guan Yu", "The Blue Heaven is dead; the Yellow Heaven shall rise. The Yellow Turbans burn our villages and plunder our people."),
        ("Zhang Fei", "Brother, Yingchuan lies just ahead. The camp fires still burn—the rebels must be gathering there."),
        ("Guan Yu", "In chaotic times, blades are the cruelest thing. Protect the people first, then break the Yellow Turbans."),
    ],
    "chapter2_intro": [
        ("Cao Cao", "Dong Zhuo misrules the court, moves the capital and burns it; a hundred li of Luoyang are scorched earth."),
        ("Guan Yu", "Banners blot the sun before Hulao Pass. Lü Bu is fierce—this battle must be fought with steady discipline."),
        ("Cao Cao", "Break their vanguard first, then cut off their retreat. The people of Luoyang must not suffer war again."),
    ],
    "chapter3_intro": [
        ("Cao Cao", "The grain at Wuchao is Yuan Shao's lifeline. Win this battle, and Hebei is ours."),
        ("Guan Yu", "The granary is heavily guarded. Once the fire starts, the enemy will fall into chaos."),
        ("Cao Cao", "Remember: burn only the grain, spare the common folk. Go quickly."),
    ],
    "chapter4_intro": [
        ("Zhou Yu", "Eight hundred thousand Cao troops descend on Jiangnan, ships linked together, seemingly immovable."),
        ("Zhuge Liang", "A chained fleet fears fire most of all. Wait for the southeast wind to rise, and we can break their formation."),
        ("Zhou Yu", "The wind has not come yet; hold the river fort first. On this river, not half a step can be yielded."),
    ],
    "chapter5_intro": [
        ("Zhuge Liang", "Autumn winds tighten at Wuzhang Plains. Sima Yi holds his walls and waits for our supplies to run out."),
        ("Zhao Yun", "Prime Minister, the northern expedition soldiers all wish to fight to the death—only your command is needed."),
        ("Zhuge Liang", "War lies in momentum, not brute force. Take the banner first, then force him to give battle."),
    ],
    "hidden_nazhong_intro": [
        ("Meng Huo", "Han troops enter our Nanzhong, cut our bamboo, burn our villages. Today none of you will return."),
        ("Zhurong", "The mountain miasma is thick; the Han are unused to the climate. No need to fight them head-on."),
        ("Meng Huo", "The men of Nanzhong never fear battle. Release the beasts—let them witness the wrath of the mountain god."),
    ],
    "hidden_beimang_intro": [
        ("Zuo Ci", "Beneath Mount Beimang, how many lords have turned to dust. Do you come for glory too?"),
        ("Guan Yu", "Glory is a drifting cloud. I only wish the world had one less war."),
        ("Zuo Ci", "Bold words. Let us see whether your blade can sever the karma of these troubled times."),
    ],
    "boss_zhangjiao": [
        ("Zhang Jiao", "The Blue Heaven is dead; the Yellow Heaven shall rise. The Han's mandate is spent—why do you defy Heaven?"),
        ("Guan Yu", "With lies you delude the people and bring chaos. Today I shall cut you down as a sacrifice to our banner."),
        ("Zhang Jiao", "Where my thunder arts rise, not a blade of grass remains. Come—let Heaven see who truly holds its mandate."),
    ],
    "boss_lvbu": [
        ("Lü Bu", "Among men, Lü Bu; among horses, Red Hare. Who dares face me to the death?"),
        ("Zhang Fei", "Three-surname slave, stop your boasting! Zhang Fei of Yan is here!"),
        ("Lü Bu", "Round-eyed thief, loud enough. Beneath my Sky Piercer, all are ants."),
    ],
    "boss_yanliang": [
        ("Yan Liang", "Yan Liang, top general of Hebei, is here. Which of Cao's generals dares step up and die?"),
        ("Guan Yu", "A marked head for sale, and you dare block my road."),
        ("Yan Liang", "Big words. Let us see whether your Green Dragon blade is faster, or my spear."),
    ],
    "boss_menghuo": [
        ("Meng Huo", "I am Meng Huo, King of Nanzhong. The Han have raided our lands again and again—today we settle this."),
        ("Zhurong", "My lord, the Han troops are weary from afar. Strike before they gain a foothold."),
        ("Meng Huo", "Good! Send out the rattan-armored warriors and the beasts—show them Nanzhong is no land to tread lightly."),
    ],
    "boss_zhouyu": [
        ("Zhou Yu", "The east wind rises at Red Cliffs; masts and oars turn to flying ash. Cao's army still does not know where the fire will come from."),
        ("Zhuge Liang", "Gongjin excels at fire attacks; I merely borrow the wind. Today we serve different lords—hold nothing back."),
        ("Zhou Yu", "Different lords indeed. Let us see whom the beacon fires on this river burn for."),
    ],
    "boss_zuoci": [
        ("Zuo Ci", "Heaven and earth are the furnace, creation the smith. Mortals dare trespass on Mount Beimang?"),
        ("Guan Yu", "Your tricks cannot hide the evil you have wrought across the Central Plains."),
        ("Zuo Ci", "Evil? In a thousand years, who will still remember today's blades? Only the Way endures."),
    ],
}

MISC = {
    "codex.back": ("返回主菜单", "Back to Main Menu"),
    "codex.title": ("图鉴", "Codex"),
    "codex.items_title": ("道具", "Items"),
    "codex.enemies_title": ("敌将", "Enemies"),
    "codex.challenges_title": ("挑战", "Challenges"),
    "codex.items_header": ("道具图鉴：{found} / {total}", "Item Codex: {found} / {total}"),
    "codex.enemies_header": ("敌将图鉴：{found} / {total}", "Enemy Codex: {found} / {total}"),
    "codex.challenges_header": ("挑战与记录", "Challenges & Records"),
    "codex.record": ("最高轮回：{cycle} ｜ 最高单局击杀：{kills} ｜ 已通关章节：{chapters}",
                     "Highest Cycle: {cycle} ｜ Best Kills in a Run: {kills} ｜ Chapters Cleared: {chapters}"),
    "codex.cleared": ("通关记录：{names}", "Clear Record: {names}"),
    "codex.cleared_none": ("尚无", "None"),
    "codex.undiscovered_item": ("？？？ [未发现]", "??? [Undiscovered]"),
    "codex.undiscovered_enemy": ("？？？（未遭遇）", "??? (Not Encountered)"),
    "codex.summary": ("图鉴：道具 {items} | 敌将 {enemies} | 通关 {chapters} 章 | 最高轮回 {cycle}",
                      "Codex: Items {items} | Enemies {enemies} | Chapters {chapters} | Best Cycle {cycle}"),
    "codex.challenge.first_clear.name": ("首战告捷", "First Victory"),
    "codex.challenge.first_clear.desc": ("通关任意一章", "Clear any chapter"),
    "codex.challenge.three_chapters.name": ("转战三章", "Three Campaigns"),
    "codex.challenge.three_chapters.desc": ("通关 3 个章节", "Clear 3 chapters"),
    "codex.challenge.all_main_chapters.name": ("天下归心", "Hearts of the Realm"),
    "codex.challenge.all_main_chapters.desc": ("通关全部 5 个主线章节", "Clear all 5 main chapters"),
    "codex.challenge.slayer_100.name": ("百人斩", "Century Slayer"),
    "codex.challenge.slayer_100.desc": ("单局击杀 100 名敌人", "Kill 100 enemies in a single run"),
    "codex.challenge.cycle_1.name": ("再入乱世", "Return to Chaos"),
    "codex.challenge.cycle_1.desc": ("进入轮回 1", "Enter Cycle 1"),
    "codex.challenge.cycle_3.name": ("百战余生", "Survivor of a Hundred Battles"),
    "codex.challenge.cycle_3.desc": ("进入轮回 3", "Enter Cycle 3"),
    "codex.challenge.curse_accepted.name": ("饮鸩止渴", "Poison to Quench Thirst"),
    "codex.challenge.curse_accepted.desc": ("在血祭祭坛接受诅咒", "Accept a curse at the Blood Altar"),
    "dialogue.hint": ("A 继续 / B 跳过", "A Continue / B Skip"),
    "dialogue.auto_on": ("自动播放：开", "Auto-play: On"),
    "dialogue.auto_off": ("自动播放：关", "Auto-play: Off"),
    "obj.default": ("清剿敌军 · 击败敌将", "Clear the enemy · Defeat the commander"),
    "obj.rally_charge": ("点将台充能 {percent}%（站入圈内坚守）", "Rally Point charge {percent}% (stand in the ring)"),
    "obj.rally_done": ("点将完成，Boss 已现身", "Rally complete — the Boss has appeared"),
    "obj.survive_clear": ("坚守 · 清空全部房间", "Survive · Clear every room"),
    "obj.survive_time": ("坚守 {elapsed} / {total} 秒", "Survive {elapsed} / {total}s"),
    "obj.defend_gate": ("守城 · 城门 {hp}/{max}", "Defend · Gate {hp}/{max}"),
    "obj.defend_timer": ("守城 {elapsed}/{total} 秒 | 城门 {hp}/{max}", "Defend {elapsed}/{total}s | Gate {hp}/{max}"),
    "obj.escape_clear": ("突围 · 清空房间后前往出口", "Escape · Clear the room, then reach the exit"),
    "obj.escape_left": ("突围剩余 {seconds} 秒", "Escape: {seconds}s left"),
    "obj.kill_general": ("斩将：击杀敌方将领", "Assassinate: Kill the enemy commander"),
    "obj.capture_full": ("夺旗 100%（占领区域）", "Capture 100% (zone held)"),
    "obj.capture_progress": ("夺旗 {percent}%（占领区域）", "Capture {percent}% (hold the zone)"),
    "obj.burn_done": ("焚粮完成：粮仓已焚毁", "Burn complete: the granary is destroyed"),
    "obj.burn_failed": ("焚粮失败：时间耗尽", "Burn failed: time ran out"),
    "obj.burn_progress": ("焚粮 {percent}% | 粮仓耐久 {hp}/{max} | 剩余 {seconds} 秒",
                          "Burn {percent}% | Granary {hp}/{max} | {seconds}s left"),
    "obj.escort_done": ("护送完成：粮车已抵达终点", "Escort complete: the supply cart reached the goal"),
    "obj.escort_failed": ("护送失败：粮车被毁", "Escort failed: the supply cart was destroyed"),
    "obj.escort_wait": ("等待玩家靠近", "Waiting for a player to approach"),
    "obj.escort_move": ("随行推进", "Advancing with escort"),
    "obj.escort_progress": ("护送粮车 {percent}% | 车体 {hp}/{max} | {state}",
                            "Escort {percent}% | Cart {hp}/{max} | {state}"),
    "obj.point_done": ("点将完成", "Rally Complete"),
    "obj.point_charge": ("点将充能 {percent}%", "Rally Charge {percent}%"),
    "obj.point_approach": ("靠近点将台开始充能", "Approach the rally point to charge"),
    "obj.curse_wait_host": ("等待主机抽取诅咒...", "Waiting for the host to draw curses..."),
    "obj.curse_choose": ("选择一项诅咒，换取奖励宝箱", "Choose a curse in exchange for a reward chest"),
    "obj.curse_chosen": ("已选择：{name}", "Selected: {name}"),
    "curse.attack_for_health": ("攻击 +{value}，最大生命 -150", "ATK +{value}, Max HP -150"),
    "curse.skill_for_health": ("技能/大招 +{value}，最大生命 -120", "Skill/Ultimate +{value}, Max HP -120"),
    "curse.damage_for_speed": ("攻击 +{value}，移速 -60", "ATK +{value}, Move speed -60"),
    "curse.attack_for_cooldown": ("攻击 +{value}，普攻变慢", "ATK +{value}, Slower basic attack"),
    "curse.health_cost_damage": ("攻击 +{value}，立即受伤 100", "ATK +{value}, Take 100 damage immediately"),
    "item.rarity_format": ("稀有度 · {rarity}", "Rarity · {rarity}"),
    "rarity.白": ("凡品", "Common"), "rarity.绿": ("良品", "Fine"),
    "rarity.红": ("珍品", "Rare"), "rarity.金": ("传世", "Legendary"),
    "rarity.诅咒": ("诅咒", "Cursed"), "rarity.锦囊": ("锦囊", "Talisman"),
    "element.无": ("无", "None"), "element.诅咒": ("诅咒", "Curse"),
    "item.unknown": ("未知道具", "Unknown Item"), "item.fallback": ("道具", "Item"),
    "shop.bought": ("购得 {name}", "Purchased {name}"),
    "shop.no_gold": ("金币不足", "Not enough gold"),
}

data = {}

for lid, level_info in dump["levels"].items():
    if lid not in LEVEL_EN:
        raise SystemExit("missing level EN: " + lid)
    data["level." + lid] = [level_info["name"], LEVEL_EN[lid]]

for it in dump["items"]:
    iid = it["id"]
    name, keyword, desc, flavor = ITEM_EN[iid]
    data["item.%s.name" % iid] = [it["name"], name]
    data["item.%s.keyword" % iid] = [it["keyword"], keyword]
    data["item.%s.desc" % iid] = [it["description"], desc]
    data["item.%s.flavor" % iid] = [it["flavor"], flavor]

for bid, b in dump["bosses"].items():
    en_name, en_title = BOSS_EN[bid]
    data["boss.%s.name" % bid] = [b["name"], en_name]
    data["boss.%s.title" % bid] = [b["title"], en_title]

for eid, en in ENEMY_EN.items():
    data["enemy." + eid] = [ENEMY_ZH[eid], en]

for cid, (pname, pdesc) in PASSIVE_EN.items():
    data["character.%s.passive_name" % cid] = [dump["characters"][cid]["passive"]["name"], pname]
    data["character.%s.passive_desc" % cid] = [dump["characters"][cid]["passive"]["desc"], pdesc]

for key, pair in MISC.items():
    data[key] = [pair[0], pair[1]]

rows = list(csv.reader(open(ROOT / "data" / "dialogue.csv", encoding="utf-8")))[1:]
counters = {}
for trigger, speaker, portrait, text in rows:
    idx = counters.get(trigger, 0)
    counters[trigger] = idx + 1
    en_speaker, en_text = DIALOGUE_EN[trigger][idx]
    data["dialogue.%s.%d.speaker" % (trigger, idx)] = [speaker, en_speaker]
    data["dialogue.%s.%d.text" % (trigger, idx)] = [text, en_text]
for trigger, lines in DIALOGUE_EN.items():
    if counters.get(trigger, 0) != len(lines):
        raise SystemExit("dialogue count mismatch: " + trigger)

out = io.StringIO()
out.write("extends RefCounted\n\n")
out.write("## Auto-generated data strings (zh, en) for levels, items, bosses, enemies,\n")
out.write("## dialogue, codex and runtime objective text. Merged by localization.gd\n")
out.write("## before data/i18n.csv overrides. Regenerate with tools/gen_localization_data.py.\n\n")
out.write("const DATA_STRINGS := {\n")
for key in sorted(data.keys()):
    zh, en = data[key]
    if zh is None:
        zh = en
    out.write('    "%s": [%s, %s],\n' % (key, json.dumps(zh, ensure_ascii=False), json.dumps(en, ensure_ascii=False)))
out.write("}\n")

open(ROOT / "game" / "scripts" / "meta" / "localization_data.gd", "w", encoding="utf-8", newline="\n").write(out.getvalue())
print("WROTE keys=", len(data))
