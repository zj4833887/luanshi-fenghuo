extends RefCounted

const ITEMS := [
    {
        "id": "G01", "name": "磨砺箭镞", "element": "金", "rarity": "白",
        "keyword": "破甲", "trigger": "hit", "effect": "echo", "every_n": 3,
        "value": 80, "effect_type": "none",
        "description": "每第 3 次命中追加 80% 攻击力的破甲伤害。",
        "flavor": "箭镞磨到发亮，甲缝自然就露出来了。"
    },
    {
        "id": "G02", "name": "铁蒺藜护腕", "element": "金", "rarity": "白",
        "keyword": "收割", "trigger": "kill", "effect": "aoe",
        "value": 50, "radius": 130, "effect_type": "none",
        "description": "击杀时对周围 130 范围造成 50% 攻击力伤害。",
        "flavor": "护腕上的倒刺从不收回去。"
    },
    {
        "id": "G03", "name": "锋锐符", "element": "金", "rarity": "白",
        "keyword": "会心", "trigger": "hit", "effect": "echo",
        "chance": 0.15, "value": 100, "effect_type": "none",
        "description": "命中时 15% 概率追加一次 100% 攻击力的会心伤害。",
        "flavor": "符纸一燃，刀锋就自己找到了骨头。"
    },
    {
        "id": "G04", "name": "白虎战意", "element": "金", "rarity": "绿",
        "keyword": "反击", "trigger": "hurt", "effect": "thorns",
        "value": 80, "radius": 170, "cooldown": 4.0, "effect_type": "none",
        "description": "受伤时反击周围 170 范围，造成 80% 攻击力伤害。",
        "flavor": "白虎不守，只换。"
    },
    {
        "id": "G05", "name": "缚魂金铃", "element": "金", "rarity": "红",
        "keyword": "斩将", "trigger": "hit", "effect": "execute",
        "every_n": 4, "value": 180, "threshold": 25, "effect_type": "none",
        "description": "每第 4 次命中追加 180% 攻击力斩击；目标生命低于 25% 时伤害翻倍。",
        "flavor": "铃响一声，名将也该收刀了。"
    },
    {
        "id": "G06", "name": "铁胎弓弦", "element": "金", "rarity": "白",
        "keyword": "蓄势", "trigger": "hit", "effect": "echo",
        "every_n": 4, "value": 110, "effect_type": "none",
        "description": "每第 4 次命中追加 110% 攻击力的穿甲伤害。",
        "flavor": "弦拉满的那一刻，甲就不算甲了。"
    },
    {
        "id": "G07", "name": "虎符残片", "element": "金", "rarity": "绿",
        "keyword": "号令", "trigger": "skill", "effect": "skill_aoe",
        "value": 70, "radius": 190, "cooldown": 4.0, "effect_type": "none",
        "description": "释放技能时号令左右，对 190 范围敌人造成 70% 攻击力伤害。",
        "flavor": "半枚虎符，也够调一支敢死队。"
    },
    {
        "id": "G08", "name": "斩马刀铭", "element": "金", "rarity": "红",
        "keyword": "断锋", "trigger": "hit", "effect": "execute",
        "every_n": 3, "value": 220, "threshold": 35, "effect_type": "none",
        "description": "每第 3 次命中追加 220% 攻击力斩击；目标生命低于 35% 时伤害翻倍。",
        "flavor": "刀铭只有两字：断锋。"
    },
    {
        "id": "W01", "name": "桃枝", "element": "木", "rarity": "白",
        "keyword": "回春", "trigger": "kill", "effect": "heal_percent",
        "value": 3, "effect_type": "none",
        "description": "击杀回复 3% 最大生命。",
        "flavor": "折一枝春，埋一个敌人。"
    },
    {
        "id": "W02", "name": "药囊", "element": "木", "rarity": "白",
        "keyword": "调息", "trigger": "interval", "effect": "low_hp_heal",
        "interval": 8.0, "value": 3, "threshold": 35, "effect_type": "none",
        "description": "每 8 秒回复 3% 最大生命；生命低于 35% 时改为 6%。",
        "flavor": "行军半日，药香比炊烟更救命。"
    },
    {
        "id": "W03", "name": "灵草香", "element": "木", "rarity": "白",
        "keyword": "同袍", "trigger": "skill", "effect": "team_heal",
        "value": 3, "radius": 260, "cooldown": 6.0, "effect_type": "none",
        "description": "释放技能时，自己与 260 范围内队友回复 3% 最大生命。",
        "flavor": "烟一起，整条战线都闻得到。"
    },
    {
        "id": "W04", "name": "青牛符", "element": "木", "rarity": "绿",
        "keyword": "召唤", "trigger": "hit", "effect": "aoe",
        "every_n": 6, "value": 120, "radius": 150, "effect_type": "none",
        "description": "每第 6 次命中召来青牛冲撞，对目标周围造成 120% 攻击力伤害。",
        "flavor": "符纸落地，牛角先从土里顶出来。"
    },
    {
        "id": "W05", "name": "神农鼎", "element": "木", "rarity": "红",
        "keyword": "百草", "trigger": "interval", "effect": "low_hp_heal",
        "interval": 12.0, "value": 5, "threshold": 50, "effect_type": "none",
        "description": "每 12 秒回复 5% 最大生命；生命低于 50% 时改为 10%。",
        "flavor": "鼎里煮的不是药，是下一口气。"
    },
    {
        "id": "W06", "name": "青囊残页", "element": "木", "rarity": "白",
        "keyword": "续命", "trigger": "kill", "effect": "heal_percent",
        "value": 2, "effect_type": "none",
        "description": "击杀回复 2% 最大生命。",
        "flavor": "残页只剩一行字：先活着。"
    },
    {
        "id": "W07", "name": "同心结", "element": "木", "rarity": "绿",
        "keyword": "同袍", "trigger": "skill", "effect": "team_heal",
        "value": 4, "radius": 300, "cooldown": 5.0, "effect_type": "none",
        "description": "释放技能时，自己与 300 范围内队友回复 4% 最大生命。",
        "flavor": "结打两遍，谁也别先散。"
    },
    {
        "id": "W08", "name": "杏林春暖", "element": "木", "rarity": "红",
        "keyword": "回生", "trigger": "interval", "effect": "low_hp_heal",
        "interval": 9.0, "value": 7, "threshold": 55, "effect_type": "none",
        "description": "每 9 秒回复 7% 最大生命；生命低于 55% 时改为 14%。",
        "flavor": "春一到，伤口自己就合了。"
    },
    {
        "id": "H01", "name": "寒铁珠", "element": "水", "rarity": "白",
        "keyword": "霜蚀", "trigger": "hit", "effect": "slow",
        "chance": 0.25, "value": 25, "duration": 2.0, "effect_type": "none",
        "description": "命中时 25% 概率减速目标 25%，持续 2 秒。",
        "flavor": "珠子贴身的瞬间，血都慢半拍。"
    },
    {
        "id": "H02", "name": "玄武鳞", "element": "水", "rarity": "白",
        "keyword": "冰甲", "trigger": "hurt", "effect": "self_slow",
        "value": 40, "radius": 170, "duration": 2.5, "cooldown": 10.0,
        "effect_type": "none",
        "description": "每 10 秒受伤时释放冰霜波，减速周围 170 范围敌人 40%，持续 2.5 秒。",
        "flavor": "玄武不追人，只让追它的人变慢。"
    },
    {
        "id": "H03", "name": "凝霜箭", "element": "水", "rarity": "白",
        "keyword": "封脉", "trigger": "hit", "effect": "freeze",
        "every_n": 5, "value": 90, "duration": 1.2, "effect_type": "none",
        "description": "每第 5 次命中冻结目标 1.2 秒。",
        "flavor": "箭到的地方，连惨叫都结冰。"
    },
    {
        "id": "H04", "name": "沧浪纹", "element": "水", "rarity": "绿",
        "keyword": "潮涌", "trigger": "kill", "effect": "kill_slow",
        "value": 35, "radius": 160, "duration": 2.0, "effect_type": "none",
        "description": "击杀时水波扩散，减速 160 范围敌人 35%，持续 2 秒。",
        "flavor": "血落进水里，浪就替你追人。"
    },
    {
        "id": "H05", "name": "寒渊珠", "element": "水", "rarity": "红",
        "keyword": "霜蚀", "trigger": "hit", "effect": "bonus_vs_slowed",
        "value": 25, "effect_type": "none",
        "description": "对被减速目标追加 25% 攻击力的霜蚀伤害。",
        "flavor": "寒渊不问来路，只收走不动的人。"
    },
    {
        "id": "H06", "name": "流云袖", "element": "水", "rarity": "白",
        "keyword": "缠足", "trigger": "hit", "effect": "slow",
        "chance": 0.20, "value": 20, "duration": 2.5, "effect_type": "none",
        "description": "命中时 20% 概率减速目标 20%，持续 2.5 秒。",
        "flavor": "袖子一扫，脚下就生了水草。"
    },
    {
        "id": "H07", "name": "镜湖石", "element": "水", "rarity": "绿",
        "keyword": "倒影", "trigger": "hurt", "effect": "shield",
        "value": 8, "cooldown": 5.0, "effect_type": "none",
        "description": "受伤时获得相当于 8% 最大生命的护盾，5 秒一次。",
        "flavor": "湖面碎了一下，碎的是影子不是人。"
    },
    {
        "id": "H08", "name": "玄冰鉴", "element": "水", "rarity": "红",
        "keyword": "冰封", "trigger": "hit", "effect": "freeze",
        "chance": 0.18, "value": 100, "duration": 1.4, "effect_type": "none",
        "description": "命中时 18% 概率冰封目标 1.4 秒。",
        "flavor": "镜里照见的，是敌人停住的样子。"
    },
    {
        "id": "F01", "name": "燎原符", "element": "火", "rarity": "白",
        "keyword": "焚身", "trigger": "hit", "effect": "burn",
        "chance": 0.25, "value": 25, "duration": 3.0, "effect_type": "none",
        "description": "命中时 25% 概率点燃目标，持续 3 秒，每秒造成 25% 攻击力伤害。",
        "flavor": "火不是从符上起的，是从人心里。"
    },
    {
        "id": "F02", "name": "朱雀羽", "element": "火", "rarity": "白",
        "keyword": "爆裂", "trigger": "kill", "effect": "aoe",
        "value": 60, "radius": 130, "effect_type": "none",
        "description": "击杀时爆裂，对周围 130 范围造成 60% 攻击力伤害。",
        "flavor": "一根羽毛落地，整队人都会亮。"
    },
    {
        "id": "F03", "name": "火油罐", "element": "火", "rarity": "白",
        "keyword": "火海", "trigger": "skill", "effect": "skill_burn",
        "value": 80, "radius": 200, "duration": 3.0, "cooldown": 5.0,
        "effect_type": "none",
        "description": "释放技能时在周围 200 范围点火，造成 80% 攻击力伤害并点燃 3 秒。",
        "flavor": "罐子碎了以后，战场才开始热。"
    },
    {
        "id": "F04", "name": "凤雏扇", "element": "火", "rarity": "绿",
        "keyword": "风助", "trigger": "skill", "effect": "skill_aoe",
        "value": 100, "radius": 230, "cooldown": 4.0, "effect_type": "none",
        "description": "释放技能时向四周煽起火焰，对 230 范围造成 100% 攻击力伤害。",
        "flavor": "扇子一合，风向就变了。"
    },
    {
        "id": "F05", "name": "焚天幡", "element": "火", "rarity": "红",
        "keyword": "蔓延", "trigger": "kill", "effect": "burn_spread",
        "value": 100, "radius": 190, "duration": 3.0, "effect_type": "none",
        "description": "被点燃的敌人死亡时，火焰蔓延至 190 范围，造成 100% 攻击力伤害并重新点燃。",
        "flavor": "幡不倒，火就不灭。"
    },
    {
        "id": "F06", "name": "焦尾琴弦", "element": "火", "rarity": "白",
        "keyword": "燎弦", "trigger": "hit", "effect": "burn",
        "chance": 0.18, "value": 55, "duration": 3.0, "effect_type": "none",
        "description": "命中时 18% 概率点燃目标 3 秒，每秒 55% 攻击力伤害。",
        "flavor": "弦是烧焦的，声也是。"
    },
    {
        "id": "F07", "name": "赤焰令", "element": "火", "rarity": "绿",
        "keyword": "火令", "trigger": "skill", "effect": "skill_burn",
        "value": 75, "radius": 210, "duration": 3.0, "cooldown": 5.0,
        "effect_type": "none",
        "description": "释放技能时点燃 210 范围 3 秒，每秒 75% 攻击力伤害。",
        "flavor": "令下，火起，不许熄。"
    },
    {
        "id": "F08", "name": "祝融血羽", "element": "火", "rarity": "红",
        "keyword": "焚身", "trigger": "kill", "effect": "aoe",
        "value": 170, "radius": 200, "effect_type": "none",
        "description": "击杀时对 200 范围造成 170% 攻击力伤害。",
        "flavor": "一根羽毛落地，整片林子都亮了。"
    },
    {
        "id": "E01", "name": "陶盾碎片", "element": "土", "rarity": "白",
        "keyword": "护体", "trigger": "hurt", "effect": "shield",
        "value": 10, "cooldown": 12.0, "effect_type": "none",
        "description": "每 12 秒受伤时获得 10% 最大生命的护体。",
        "flavor": "陶片挡不住刀，但能挡一口气。"
    },
    {
        "id": "E02", "name": "磐石纹", "element": "土", "rarity": "白",
        "keyword": "厚土", "trigger": "passive", "effect": "none",
        "value": 120, "effect_type": "max_health",
        "description": "最大生命 +120。",
        "flavor": "纹在甲内，像把山穿在身上。"
    },
    {
        "id": "E03", "name": "土符", "element": "土", "rarity": "白",
        "keyword": "震地", "trigger": "hurt", "effect": "self_slow",
        "value": 100, "radius": 150, "duration": 0.8, "cooldown": 15.0,
        "effect_type": "none",
        "description": "每 15 秒受伤时震地，减速周围 150 范围敌人 80%，持续 0.8 秒。",
        "flavor": "地面一沉，所有人的脚都慢了。"
    },
    {
        "id": "E04", "name": "龟甲", "element": "土", "rarity": "绿",
        "keyword": "守拙", "trigger": "interval", "effect": "shield",
        "interval": 10.0, "value": 8, "effect_type": "none",
        "description": "每 10 秒获得 8% 最大生命的护体。",
        "flavor": "龟不争先，所以活得久。"
    },
    {
        "id": "E05", "name": "城垣心法", "element": "土", "rarity": "红",
        "keyword": "同袍", "trigger": "hurt", "effect": "team_heal",
        "value": 5, "radius": 220, "cooldown": 8.0, "effect_type": "none",
        "description": "受伤时，自己与 220 范围内队友回复 5% 最大生命。",
        "flavor": "城不是墙，是站在墙里的人。"
    },
    {
        "id": "E06", "name": "夯土符", "element": "土", "rarity": "白",
        "keyword": "厚土", "trigger": "passive", "effect": "none",
        "value": 70, "effect_type": "max_health",
        "description": "最大生命 +70。",
        "flavor": "一层土一层命，夯得越实站得越久。"
    },
    {
        "id": "E07", "name": "镇山印", "element": "土", "rarity": "绿",
        "keyword": "震地", "trigger": "hurt", "effect": "self_slow",
        "value": 70, "radius": 190, "duration": 1.2, "cooldown": 12.0,
        "effect_type": "none",
        "description": "每 12 秒受伤时震地，减速周围 190 范围敌人 70%，持续 1.2 秒。",
        "flavor": "印一落，山就替人站稳了。"
    },
    {
        "id": "E08", "name": "山河鼎", "element": "土", "rarity": "红",
        "keyword": "守拙", "trigger": "interval", "effect": "shield",
        "interval": 8.0, "value": 12, "effect_type": "none",
        "description": "每 8 秒获得 12% 最大生命的护体。",
        "flavor": "鼎有三足，一足镇山，一足镇河。"
    },
    {
        "id": "R01", "name": "青龙偃月刀碎片", "element": "无", "rarity": "金",
        "keyword": "刀势", "trigger": "ult", "effect": "ult_aoe",
        "value": 150, "radius": 260, "effect_type": "none",
        "description": "释放大招时追加一圈刀气，对 260 范围造成 150% 攻击力伤害。",
        "flavor": "刀锋过处，青龙自己会转弯。"
    },
    {
        "id": "R02", "name": "龙胆亮银枪穗", "element": "无", "rarity": "金",
        "keyword": "连击", "trigger": "hit", "effect": "echo",
        "every_n": 10, "value": 120, "effect_type": "none",
        "description": "每第 10 次命中，枪势爆发，追加 120% 攻击力伤害。",
        "flavor": "枪穗还在抖，人已经到下一排了。"
    },
    {
        "id": "R03", "name": "丈八蛇矛碎片", "element": "无", "rarity": "金",
        "keyword": "反伤", "trigger": "hurt", "effect": "thorns",
        "value": 25, "radius": 190, "cooldown": 2.0, "effect_type": "none",
        "description": "受伤时反弹 25% 伤害给周围 190 范围敌人。",
        "flavor": "矛头朝前，矛尾也不认输。"
    },
    {
        "id": "R04", "name": "养由基弓弦", "element": "无", "rarity": "金",
        "keyword": "穿云", "trigger": "skill", "effect": "skill_aoe",
        "value": 70, "radius": 240, "cooldown": 3.0, "effect_type": "none",
        "description": "释放技能时向四周射出贯穿箭，对 240 范围造成 70% 攻击力伤害。",
        "flavor": "弦响之前，箭已经想好了路。"
    },
    {
        "id": "R05", "name": "羽扇纶巾", "element": "无", "rarity": "金",
        "keyword": "借风", "trigger": "skill", "effect": "skill_burn",
        "value": 60, "radius": 230, "duration": 4.0, "cooldown": 6.0,
        "effect_type": "none",
        "description": "释放技能时借来东风，点燃 230 范围敌人 4 秒，每秒 60% 攻击力伤害。",
        "flavor": "风是借的，火是还的。"
    },
    {
        "id": "R06", "name": "太平要术", "element": "无", "rarity": "金",
        "keyword": "黄天", "trigger": "skill", "effect": "skill_aoe",
        "value": 220, "radius": 320, "cooldown": 3.0, "effect_type": "none",
        "description": "释放技能时黄天当立，对 320 范围造成 220% 攻击力伤害。",
        "flavor": "苍天已死，黄天替你把战场清一遍。"
    },
    {
        "id": "R07", "name": "霸王戟", "element": "无", "rarity": "金",
        "keyword": "破军", "trigger": "hit", "effect": "execute",
        "every_n": 2, "value": 300, "threshold": 45, "effect_type": "none",
        "description": "每第 2 次命中追加 300% 攻击力斩击；目标生命低于 45% 时伤害翻倍。",
        "flavor": "戟尖扫过之处，只剩一个答案。"
    },
    {
        "id": "R08", "name": "青囊天书", "element": "无", "rarity": "金",
        "keyword": "活死人", "trigger": "skill", "effect": "team_heal",
        "value": 12, "radius": 400, "cooldown": 4.0, "effect_type": "none",
        "description": "释放技能时，自己与 400 范围内队友回复 12% 最大生命。",
        "flavor": "书页一翻，满地的血都往回走。"
    },
    {
        "id": "C01", "name": "嗜血蛊", "element": "诅咒", "rarity": "诅咒",
        "keyword": "血债", "effect_type": "curse_attack_for_health", "value": 30,
        "description": "攻击 +30；最大生命 -150。",
        "flavor": "刀口舔血，血也舔刀。"
    },
    {
        "id": "C02", "name": "枯脉针", "element": "诅咒", "rarity": "诅咒",
        "keyword": "透支", "effect_type": "curse_skill_for_health", "value": 40,
        "description": "技能伤害 +40；最大生命 -120。",
        "flavor": "针入枯脉，下一招强得像回光。"
    },
    {
        "id": "C03", "name": "蚀骨玉", "element": "诅咒", "rarity": "诅咒",
        "keyword": "沉步", "effect_type": "curse_damage_for_speed", "value": 15,
        "description": "攻击 +15；移速 -60。",
        "flavor": "玉越戴越亮，腿越走越沉。"
    },
    {
        "id": "C04", "name": "缚魂锁", "element": "诅咒", "rarity": "诅咒",
        "keyword": "迟滞", "effect_type": "curse_attack_for_cooldown", "value": 25,
        "description": "攻击 +25；普攻间隔 +0.08 秒。",
        "flavor": "锁住的不是魂，是你出刀的手。"
    },
    {
        "id": "C05", "name": "血祭香", "element": "诅咒", "rarity": "诅咒",
        "keyword": "祭命", "effect_type": "curse_health_cost_damage", "value": 50,
        "description": "攻击 +50；拾取时立即失去 100 生命。",
        "flavor": "香点三炷，第一炷烧的是自己。"
    },
    {
        "id": "T01", "name": "火计锦囊", "element": "无", "rarity": "锦囊",
        "keyword": "火计", "effect_type": "talisman_fire", "value": 70,
        "talisman": true, "cooldown": 18.0,
        "description": "主动：向前方放火，造成范围伤害；冷却 18 秒。",
        "flavor": "锦囊里没有兵，只有一场火。"
    },
    {
        "id": "T02", "name": "疾行锦囊", "element": "无", "rarity": "锦囊",
        "keyword": "疾行", "effect_type": "talisman_dash", "value": 260,
        "talisman": true, "cooldown": 14.0,
        "description": "主动：向面朝方向疾冲；冷却 14 秒。",
        "flavor": "打不过的时候，腿也是兵器。"
    },
    {
        "id": "T03", "name": "回春锦囊", "element": "无", "rarity": "锦囊",
        "keyword": "回春", "effect_type": "talisman_heal", "value": 180,
        "talisman": true, "cooldown": 22.0,
        "description": "主动：立即回复 180 生命；冷却 22 秒。",
        "flavor": "春天装在布袋里，要用的时候再放出来。"
    },
]

static func get_random_item() -> Dictionary:
    return ITEMS[randi() % ITEMS.size()]

## Per-item icon file name, without extension. The artist delivered one icon
## per authored item (icon_<ID>.png under assets/ui/icon/), so any panel that
## shows an item should ask here first instead of reusing the seven element
## glyphs. Returns "" when no dedicated art exists, which lets the caller fall
## back to the element icon for demo/legacy entries.
static func get_icon(item_id: String) -> String:
    if item_id == "":
        return ""
    var file_name := "icon_%s" % item_id
    var path := "res://assets/ui/icon/%s.png" % file_name
    if not ResourceLoader.exists(path):
        return ""
    return file_name

static func get_item(item_id: String) -> Dictionary:
    for item in ITEMS:
        if str(item.get("id", "")) == item_id:
            return item
    return {}

static func get_talismans() -> Array:
    var talismans := []
    for item in ITEMS:
        if item.get("talisman", false):
            talismans.append(item)
    return talismans

static func get_talisman(item_id: String) -> Dictionary:
    for item in ITEMS:
        if item.get("id", "") == item_id and item.get("talisman", false):
            return item
    return {}

static func get_cursed_items() -> Array:
    var cursed_items := []
    for item in ITEMS:
        if item["element"] == "诅咒":
            cursed_items.append(item)
    return cursed_items

static func get_random_normal_item() -> Dictionary:
    var roll := randi() % 100
    if roll < 12:
        var cursed := get_cursed_items()
        return cursed[randi() % cursed.size()]
    if roll < 22:
        var talismans := get_talismans()
        return talismans[randi() % talismans.size()]
    var normal_items := []
    for item in ITEMS:
        if item["element"] != "诅咒" and not item.get("talisman", false) and not is_relic(item):
            normal_items.append(item)
    return normal_items[randi() % normal_items.size()]

## Relics (rarity 金) are the run-defining drops, so they are kept out of the
## ordinary pool and handed out by bosses instead. Bosses draw from this list
## without replacement so a run cannot waste two bosses on the same relic.
static func is_relic(item: Dictionary) -> bool:
    return str(item.get("rarity", "")) == "金"

static func get_relics() -> Array:
    var relics := []
    for item in ITEMS:
        if is_relic(item):
            relics.append(item)
    return relics

## Returns an unclaimed relic, or an empty dictionary when the run already owns
## every relic. `owned_ids` is the list of item ids the players already hold.
static func get_unclaimed_relic(owned_ids: Array) -> Dictionary:
    var available := []
    for item in get_relics():
        if not owned_ids.has(str(item.get("id", ""))):
            available.append(item)
    if available.is_empty():
        return {}
    return available[randi() % available.size()]

## Boss drop preference: hand out the first signature relic the party does not
## own yet, otherwise fall back to any unclaimed relic. Signature ids come from
## BossDatabase so each boss can advertise its own run-defining drop.
static func get_unclaimed_relic_prefer(preferred_ids: Array, owned_ids: Array) -> Dictionary:
    for preferred in preferred_ids:
        var item_id := str(preferred)
        if item_id == "" or owned_ids.has(item_id):
            continue
        var item: Dictionary = get_item(item_id)
        if not item.is_empty() and is_relic(item):
            return item
    return get_unclaimed_relic(owned_ids)

static func apply_item_effects(player: Node, item: Dictionary) -> void:
    var effect_type: String = item.get("effect_type", "damage")
    if effect_type == "" or effect_type == "none":
        return
    var value = item.get("value", 0)
    if value is float:
        value = int(value)
    match effect_type:
        "damage":
            player.attack_damage += value
        "damage_percent":
            player.attack_damage = int(player.attack_damage * (1.0 + value / 100.0))
        "skill_damage":
            player.skill_damage += value
            player.ultimate_damage += value
        "max_health":
            player.maximum_health += value
            player.current_health += value
            player.health_changed.emit(player.current_health, player.maximum_health)
        "heal":
            player.heal(value)
        "speed":
            player.move_speed += value
        "crit_damage":
            player.attack_damage += int(value / 2.0)
        "kill_attack_buff":
            player.attack_damage += int(value / 2.0)
        "heal_on_kill":
            player.attack_damage += 1
        "regen":
            player.maximum_health += value
            player.current_health = player.maximum_health
            player.health_changed.emit(player.current_health, player.maximum_health)
        "curse_attack_for_health":
            player.maximum_health = maxi(player.maximum_health - 150, 200)
            player.current_health = mini(player.current_health, player.maximum_health)
            player.attack_damage += value
            player.health_changed.emit(player.current_health, player.maximum_health)
        "curse_skill_for_health":
            player.maximum_health = maxi(player.maximum_health - 120, 200)
            player.current_health = mini(player.current_health, player.maximum_health)
            player.skill_damage += value
            player.ultimate_damage += value
            player.health_changed.emit(player.current_health, player.maximum_health)
        "curse_damage_for_speed":
            player.move_speed = maxf(player.move_speed - 60.0, 160.0)
            player.attack_damage += value
        "curse_attack_for_cooldown":
            player.attack_cooldown += 0.08
            player.attack_damage += value
        "curse_health_cost_damage":
            player.attack_damage += value
            if player.has_method("take_damage"):
                player.take_damage(100)
