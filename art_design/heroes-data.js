/* ============================================================
   乱世烽火 · 武将数据
   每个角色的配色、装备、面部与武器配置
   ============================================================ */
window.HEROES = [
  {
    id: 'guanyu',
    no: '01',
    name: '关羽',
    en: 'GUAN YU',
    title: '武圣',
    role: '近战重型',
    element: '火',
    elementClass: 'rd',
    tags: [['近战重型','cy'],['火 · 爆发','rd'],['阵前先锋','']],
    accentClass: '',
    stats: [['生命 HP','1200',92,'rd'],['攻击 ATK','56',78,''],['机动 MOB','62',52,'']],
    palette: [['#1e4a3b','#1E4A3B'],['#1d2c3a','#1D2C3A'],['#b52326','#B52326'],['#ecc05a','#ECC05A'],['#3fe4ff','#3FE4FF']],
    proportion: [['身高','7.2 头'],['肩宽','2.4 头'],['武器长','2.4m','gd']],
    weapon: {
      name: '青龙偃月刀', rarity: 'LEGENDARY',
      desc: '全长 2.4 米 · 重 82 斤 · 刀身泛青，刃口带冷光拖影',
      specs: [['斩击范围','210°'],['蓄力时间','0.45s'],['怒气转化','+8','gd']]
    },
    skills: [
      ['J','青龙斩','向前挥出大范围刀势，命中积攒怒气','0.45s',false],
      ['K','赤兔突进','快速冲刺，短暂无视敌人碰撞','1.2s',false],
      ['L','拖刀斩','蓄力横扫，怒气越高伤害越高','8.0s',false],
      ['U','春秋偃月','三段范围斩击，消耗 100 怒气','ULT',true]
    ],
    notes: [
      ['倒三角轮廓','肩宽 2.4 头，腰封收窄，形成压迫感的重型剪影。'],
      ['三点识别','红缨、长髯、偃月刀——任何距离都能一眼认出。'],
      ['冷光轮廓','左缘统一加青色描边，与暗部形成赛博硬核质感。']
    ],
    config: {
      robe: ['#347d5f','#1e4a3b','#08170f'],
      cape: ['#1a4b3a','#0c281f','#030a07'],
      capeEdge: '#2f8a68', capeDark: '#04120c',
      plate: ['#5b7a99','#31495f','#16232f','#070d13'],
      plate2: ['#456078','#1d2c3a','#0a1219'],
      accent: ['#fff6d4','#ecc05a','#a8741f','#563607'],
      accentDark: '#3d2607', accentHi: '#ffe3a0',
      blade: ['#ddf8ff','#6edaf0','#14809f','#054e66'],
      skin: ['#f0cca9','#d5a67e','#8e6244'],
      leg: ['#33495f','#16222e','#060c12'],
      legDark: '#0f1a23', legDark2: '#0a131b',
      boot: '#070c11',
      hair: '#0d0e12', hair2: '#181a20', hair3: '#2f323b',
      brow: '#13100d', eye: '#0c0907', mouth: '#5e3b28',
      hi: '#bff0ff', glow: '#3fe4ff', rim: '#d3f8ff',
      shade: '#03101a', lineDark: '#06140d', plateLine: '#6789a5',
      wpnWood: '#28190d', wpnWood2: '#8a6435',
      hasCape: true, beard: 'long', headgear: 'helmet', plume: true,
      hairStyle: 'long', weapon: 'glaive', skirtStyle: 'armor',
      eyeGlow: '#8df2ff'
    }
  },
  {
    id: 'zhaoyun',
    no: '02',
    name: '赵云',
    en: 'ZHAO YUN',
    title: '龙胆',
    role: '近战敏捷',
    element: '水',
    elementClass: 'cy',
    tags: [['近战敏捷','cy'],['水 · 连击',''],['突进突击','']],
    accentClass: 'rd',
    stats: [['生命 HP','980',74,'rd'],['攻击 ATK','64',86,''],['机动 MOB','88',94,'']],
    palette: [['#2a6e88','#2A6E88'],['#26414f','#26414F'],['#8df2ff','#8DF2FF'],['#eaf6ff','#EAF6FF'],['#c8302c','#C8302C']],
    proportion: [['身高','7.4 头'],['肩宽','2.1 头'],['枪长','3.0m','gd']],
    weapon: {
      name: '龙胆亮银枪', rarity: 'EPIC',
      desc: '全长 3.0 米 · 枪身银白 · 突刺带水流拖尾',
      specs: [['突刺距离','320'],['连击段数','5 段'],['冲刺冷却','1.2s','gd']]
    },
    skills: [
      ['J','龙胆突刺','向前快速刺出，可连按衔接五段','0.32s',false],
      ['K','七进七出','短距离穿身，命中后立刻刷新','1.2s',false],
      ['L','白龙回旋','原地旋枪，击退周围敌人','7.0s',false],
      ['U','长坂英魂','持续突进斩击，消耗 100 怒气','ULT',true]
    ],
    notes: [
      ['纵向剪影','瘦高身型 + 长枪，与关羽形成明确对比。'],
      ['动势优先','披风与枪缨统一向右飘，强调速度感。'],
      ['冷白高光','银白枪身作为画面最亮点，指引视线。']
    ],
    config: {
      robe: ['#3a8ba8','#2a6e88','#0a2430'],
      cape: ['#1e5f78','#0d3346','#04141c'],
      capeEdge: '#3d9cc0', capeDark: '#04141c',
      plate: ['#7fb4cc','#4a7f9c','#26414f','#0a1a24'],
      plate2: ['#5f94b0','#33566a','#122430'],
      accent: ['#ffffff','#8df2ff','#3fa8c8','#0a4a60'],
      accentDark: '#0a3040', accentHi: '#eaf6ff',
      blade: ['#ffffff','#e8fbff','#8fd8ee','#2a7f9c'],
      skin: ['#f2d0ae','#d8a880','#8e6244'],
      leg: ['#4a7f9c','#24404f','#0a1a24'],
      legDark: '#122430', legDark2: '#0c1a24',
      boot: '#081018',
      hair: '#101820', hair2: '#1c2830', hair3: '#33414a',
      brow: '#101820', eye: '#0a1218', mouth: '#5e3b28',
      hi: '#d6f6ff', glow: '#8df2ff', rim: '#eafcff',
      shade: '#04121a', lineDark: '#061a24', plateLine: '#9fc8dc',
      wpnWood: '#1a2630', wpnWood2: '#8fb0c0',
      hasCape: true, beard: 'goatee', headgear: 'helmet', plume: false,
      hairStyle: 'long', weapon: 'spear', skirtStyle: 'armor',
      eyeGlow: '#eaf6ff'
    }
  },
  {
    id: 'zhangfei',
    no: '03',
    name: '张飞',
    en: 'ZHANG FEI',
    title: '燕人',
    role: '坦克',
    element: '土',
    elementClass: '',
    tags: [['坦克','cy'],['土 · 嘲讽','gd'],['前排承伤','']],
    accentClass: 'gd',
    stats: [['生命 HP','1650',100,'rd'],['攻击 ATK','48',62,''],['机动 MOB','44',32,'']],
    palette: [['#5a4020','#5A4020'],['#3a2c18','#3A2C18'],['#ffc247','#FFC247'],['#a08040','#A08040'],['#3fe4ff','#3FE4FF']],
    proportion: [['身高','7.0 头'],['肩宽','2.8 头'],['矛长','2.6m','gd']],
    weapon: {
      name: '丈八蛇矛', rarity: 'EPIC',
      desc: '全长 2.6 米 · 矛头蛇形 · 挥击带沙尘拖尾',
      specs: [['横扫范围','260°'],['嘲讽半径','420'],['承伤减免','-18%','gd']]
    },
    skills: [
      ['J','蛇矛横扫','大范围横扫，命中积攒怒气','0.55s',false],
      ['K','怒吼','范围内敌人短暂僵直并强制仇恨','9.0s',false],
      ['L','燕人冲阵','向前冲撞，撞飞路径上的敌人','6.5s',false],
      ['U','当阳断喝','全场嘲讽 + 减伤，消耗 100 怒气','ULT',true]
    ],
    notes: [
      ['体块最宽','肩宽 2.8 头，全队最重的视觉重量。'],
      ['暖金主色','土属性用暖金压住，避免与关羽撞色。'],
      ['低重心','腿短、靴大，强调「站桩不可撼动」。']
    ],
    config: {
      robe: ['#7a5a30','#5a4020','#1c1408'],
      cape: ['#4a3418','#2a1e0c','#0e0a04'],
      capeEdge: '#8a6a38', capeDark: '#100a04',
      plate: ['#a08048','#6e5428','#3a2c18','#120c04'],
      plate2: ['#8a6a38','#4a3a1c','#241a0c'],
      accent: ['#fff2c0','#ffc247','#c08a20','#6a4a08'],
      accentDark: '#3a2604', accentHi: '#ffe3a0',
      blade: ['#ffffff','#f0e0b0','#a08040','#4a3410'],
      skin: ['#e0b48c','#c09068','#7a5238'],
      leg: ['#6e5428','#3a2c18','#120c04'],
      legDark: '#241a0c', legDark2: '#1a1208',
      boot: '#0c0804',
      hair: '#141519', hair2: '#22242a', hair3: '#3a3d45',
      brow: '#0e0f12', eye: '#0a0b0e', mouth: '#4a2a18',
      hi: '#ffe9b8', glow: '#ffc247', rim: '#fff2cc',
      shade: '#120c04', lineDark: '#180f04', plateLine: '#c0a070',
      wpnWood: '#2a1a0c', wpnWood2: '#a08050',
      hasCape: true, beard: 'short', headgear: 'helmet', plume: true,
      hairStyle: 'long', weapon: 'spear', skirtStyle: 'armor',
      eyeGlow: '#ffc247'
    }
  },
  {
    id: 'huangzhong',
    no: '04',
    name: '黄忠',
    en: 'HUANG ZHONG',
    title: '老将',
    role: '远程弓手',
    element: '金',
    elementClass: 'gd',
    tags: [['远程弓手','cy'],['金 · 穿透','gd'],['后排输出','']],
    accentClass: 'gd',
    stats: [['生命 HP','860',64,'rd'],['攻击 ATK','72',92,''],['机动 MOB','54',44,'']],
    palette: [['#7a5e22','#7A5E22'],['#4a3a18','#4A3A18'],['#ffe3a0','#FFE3A0'],['#3fe4ff','#3FE4FF'],['#b52326','#B52326']],
    proportion: [['身高','7.1 头'],['肩宽','2.2 头'],['弓长','1.4m','gd']],
    weapon: {
      name: '穿云弓', rarity: 'EPIC',
      desc: '弓长 1.4 米 · 金丝缠弦 · 满蓄力时箭矢泛金光',
      specs: [['射程','900'],['满蓄力','1.1s'],['穿透目标','3 人','gd']]
    },
    skills: [
      ['J','连射','快速射击，可移动中释放','0.6s',false],
      ['K','后跃','向后跃起并射出一箭','3.0s',false],
      ['L','穿云箭','蓄力射击，穿透直线上的敌人','7.5s',false],
      ['U','百步穿杨','锁定标记，连续射出九箭','ULT',true]
    ],
    notes: [
      ['老年体态','略微前倾的肩线，暗示经验与沉稳。'],
      ['金色点缀','弓与护腕为画面唯一高饱和金色。'],
      ['白色须发','须发用冷白而非纯白，避免抢高光。']
    ],
    config: {
      robe: ['#9a7a32','#7a5e22','#241c08'],
      cape: ['#6a5020','#3a2c10','#140e04'],
      capeEdge: '#a08840', capeDark: '#140e04',
      plate: ['#c0a050','#8a6c28','#4a3a18','#1a1204'],
      plate2: ['#a88a40','#5a4620','#2a2008'],
      accent: ['#fffbe8','#ffe3a0','#d0a840','#7a5a10'],
      accentDark: '#4a3408', accentHi: '#fffbe8',
      blade: ['#ffffff','#fff4cc','#d8b050','#6a4a10'],
      skin: ['#e8c09c','#c89a74','#7e5840'],
      leg: ['#8a6c28','#4a3a18','#1a1204'],
      legDark: '#2a2008', legDark2: '#201806',
      boot: '#100c04',
      hair: '#b8b0a0', hair2: '#d8d0c0', hair3: '#8a8478',
      brow: '#a8a090', eye: '#3a3028', mouth: '#5a3a28',
      hi: '#fff6d8', glow: '#ffe3a0', rim: '#fffbe8',
      shade: '#1a1204', lineDark: '#1a1204', plateLine: '#d8bc78',
      wpnWood: '#3a2a10', wpnWood2: '#c0a050',
      hasCape: true, beard: 'long', headgear: 'helmet', plume: false,
      hairStyle: 'long', weapon: 'bow', skirtStyle: 'robe',
      eyeGlow: '#ffe3a0'
    }
  },
  {
    id: 'zhugeliang',
    no: '05',
    name: '诸葛亮',
    en: 'ZHUGE LIANG',
    title: '卧龙',
    role: '军师',
    element: '木',
    elementClass: 'vi',
    tags: [['军师','cy'],['木 · 控制','vi'],['范围辅助','']],
    accentClass: 'vi',
    stats: [['生命 HP','760',56,'rd'],['攻击 ATK','44',54,''],['机动 MOB','58',48,'']],
    palette: [['#4a3470','#4A3470'],['#2a1e40','#2A1E40'],['#c9b0ff','#C9B0FF'],['#3fe4ff','#3FE4FF'],['#eaf6ff','#EAF6FF']],
    proportion: [['身高','7.3 头'],['肩宽','2.0 头'],['扇长','0.8m','gd']],
    weapon: {
      name: '白羽扇', rarity: 'RARE',
      desc: '扇长 0.8 米 · 白羽镶金 · 挥动时带风纹粒子',
      specs: [['施法距离','720'],['控制时长','1.6s'],['冷却缩减','-12%','gd']]
    },
    skills: [
      ['J','风刃','扇形风刃，命中减速','0.8s',false],
      ['K','八阵图','地面生成减速法阵','5.0s',false],
      ['L','借东风','推开周围敌人并为队友加速','8.0s',false],
      ['U','火计','大范围持续灼烧，消耗 100 怒气','ULT',true]
    ],
    notes: [
      ['长袍剪影','下摆延展至地面，形成三角形稳定构图。'],
      ['紫色主调','木属性用紫，与全队形成明确的语义区分。'],
      ['轻量装备','几乎无甲，靠布料层次制造信息量。']
    ],
    config: {
      robe: ['#6a4c98','#4a3470','#140c24'],
      cape: ['#3a2858','#221640','#0c0618'],
      capeEdge: '#8a6ab8', capeDark: '#0c0618',
      plate: ['#8a6ab8','#5a4088','#2a1e40','#100a1c'],
      plate2: ['#7a5aa8','#3a2858','#1a1028'],
      accent: ['#ffffff','#c9b0ff','#8a6ac8','#4a2e80'],
      accentDark: '#2a1450', accentHi: '#e8dcff',
      blade: ['#ffffff','#e8dcff','#a888e0','#4a2e80'],
      skin: ['#f0ccaa','#d4a880','#8a6244'],
      leg: ['#5a4088','#2a1e40','#100a1c'],
      legDark: '#1a1028', legDark2: '#140c20',
      boot: '#0a0614',
      hair: '#1a1424', hair2: '#2a2238', hair3: '#403850',
      brow: '#1a1424', eye: '#120c1a', mouth: '#5a3a28',
      hi: '#e8dcff', glow: '#c9b0ff', rim: '#f4ecff',
      shade: '#140c24', lineDark: '#100a1c', plateLine: '#b0a0d8',
      wpnWood: '#2a1e14', wpnWood2: '#c9b0ff',
      hasCape: true, beard: 'goatee', headgear: 'hat', plume: false,
      hairStyle: 'long', weapon: 'fan', skirtStyle: 'robe',
      eyeGlow: '#e8dcff'
    }
  },
  {
    id: 'huaxiong',
    no: '06',
    name: '华雄',
    en: 'HUA XIONG',
    title: '西凉骁将',
    role: 'BOSS · 敌将',
    element: '暗',
    elementClass: 'rd',
    tags: [['BOSS','rd'],['暗 · 狂暴','rd'],['第 2 章敌将','']],
    accentClass: 'rd',
    stats: [['生命 HP','4800',100,'rd'],['攻击 ATK','96',100,''],['机动 MOB','70',64,'']],
    palette: [['#7a1a22','#7A1A22'],['#4a1018','#4A1018'],['#ff4d5e','#FF4D5E'],['#1d2c3a','#1D2C3A'],['#eaf6ff','#EAF6FF']],
    proportion: [['身高','7.6 头'],['肩宽','2.6 头'],['戟长','2.2m','gd']],
    weapon: {
      name: '断岳戟', rarity: 'BOSS',
      desc: '全长 2.2 米 · 双面开刃 · 血量过半后泛血光',
      specs: [['横扫范围','240°'],['二阶段','50% HP'],['护甲','180','gd']]
    },
    skills: [
      ['J','断岳横扫','大范围横扫，命中后短暂硬直','0.70s',false],
      ['K','西凉铁骑','召唤骑兵冲撞直线','12.0s',false],
      ['L','血怒','血量过半进入狂暴，攻击 +40%','—',false],
      ['U','裂地','跳起砸地，范围击飞','ULT',true]
    ],
    notes: [
      ['压迫感优先','身高 7.6 头，比玩家角色高半头。'],
      ['血红主调','全身偏暗红，与玩家的青绿形成对抗色。'],
      ['二阶段变化','血量过半后戟身与眼睛同时泛红。']
    ],
    config: {
      robe: ['#8a2028','#5a1418','#1a0608'],
      cape: ['#5a1418','#2a080c','#0e0304'],
      capeEdge: '#a83038', capeDark: '#0e0304',
      plate: ['#a82836','#6a1820','#3a0c12','#120406'],
      plate2: ['#8a2028','#4a1018','#24080c'],
      accent: ['#ffd0d0','#ff4d5e','#a81f2e','#5a0a12'],
      accentDark: '#2a0408', accentHi: '#ffb0b0',
      blade: ['#ffffff','#ffd0d0','#c03040','#5a0a12'],
      skin: ['#d8ac88','#b8875f','#6e4830'],
      leg: ['#6a1820','#3a0c12','#120406'],
      legDark: '#24080c', legDark2: '#1a0608',
      boot: '#080204',
      hair: '#180608', hair2: '#2a0c10', hair3: '#4a1a20',
      brow: '#0e0406', eye: '#080204', mouth: '#4a1418',
      hi: '#ffb0b0', glow: '#ff4d5e', rim: '#ffd0d0',
      shade: '#120406', lineDark: '#120406', plateLine: '#c06070',
      wpnWood: '#2a0a0c', wpnWood2: '#a83038',
      hasCape: true, beard: 'short', headgear: 'helmet', plume: true,
      hairStyle: 'long', weapon: 'halberd', skirtStyle: 'armor',
      spikes: true, eyeGlow: '#ff4d5e'
    }
  }
];
