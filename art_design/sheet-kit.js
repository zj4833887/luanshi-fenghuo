/* ============================================================
   乱世烽火 · SHEET KIT
   把 hero-kit / scene-kit 生成的画面排成 1920×1080 设计图。

   为什么不用 HTML：
   旧版靠 HTML+CSS 排版，导出依赖本机 Chrome。这里改为纯 SVG
   合成，排版坐标可精确控制，也不受字体/斜切角裁切影响。
   ============================================================ */
(function (global) {
  'use strict';

  var W = 1920, H = 1080;

  var C = {
    bg0: '#04060a', bg1: '#0b131c',
    ink: '#0b131c', steel: '#1d2c3a',
    cyan: '#3fe4ff', cyan2: '#8df2ff', cyanD: '#0a7f9e',
    red: '#ff4d5e', red2: '#ff8f7a', redD: '#a81f2e',
    gold: '#ffc247', gold2: '#ffe3a0',
    violet: '#9b6bff', violet2: '#c9b0ff',
    white: '#eaf6ff', dim: '#8ba3b8', faint: '#566d81'
  };

  var F_DISP = "'Noto Sans CJK SC','Microsoft YaHei UI',sans-serif";
  var F_BODY = "'Noto Sans CJK SC','Microsoft YaHei UI',sans-serif";
  var F_NUM = "'Noto Sans Mono CJK SC','Bahnschrift Condensed',monospace";

  function n(v) { return Math.round(v * 10) / 10; }

  function esc(s) {
    return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  }

  /* ---------- 内嵌 SVG：把子图的 <svg> 换成带定位与尺寸的 ---------- */
  function embed(svgStr, x, y, w, h) {
    return svgStr.replace(/<svg([^>]*)>/, function (m, attrs) {
      /* 去掉子图自带的尺寸与对齐属性，避免重复 */
      attrs = attrs
        .replace(/\s(width|height|preserveAspectRatio|x|y)="[^"]*"/g, '');
      return '<svg' + attrs + ' x="' + n(x) + '" y="' + n(y) +
        '" width="' + n(w) + '" height="' + n(h) + '" preserveAspectRatio="xMidYMid meet">';
    });
  }

  /* ---------- 文字 ---------- */
  function txt(x, y, s, o) {
    o = o || {};
    var attrs = 'x="' + n(x) + '" y="' + n(y) + '"' +
      ' font-family="' + (o.f || F_BODY) + '"' +
      ' font-size="' + (o.s || 13) + '"' +
      ' fill="' + (o.c || C.dim) + '"';
    if (o.ls != null) attrs += ' letter-spacing="' + o.ls + '"';
    if (o.w) attrs += ' font-weight="' + o.w + '"';
    if (o.a) attrs += ' text-anchor="' + o.a + '"';
    if (o.op != null) attrs += ' opacity="' + o.op + '"';
    return '<text ' + attrs + '>' + esc(s) + '</text>';
  }

  /* ---------- 斜切角矩形 ---------- */
  function chamferPath(x, y, w, h, cut) {
    cut = cut || 14;
    return 'M' + n(x + cut) + ' ' + n(y) +
      ' L' + n(x + w) + ' ' + n(y) +
      ' L' + n(x + w) + ' ' + n(y + h - cut) +
      ' L' + n(x + w - cut) + ' ' + n(y + h) +
      ' L' + n(x) + ' ' + n(y + h) +
      ' L' + n(x) + ' ' + n(y + cut) + ' Z';
  }

  function panel(x, y, w, h, o) {
    o = o || {};
    var cut = o.cut || 16;
    var fill = o.fill || 'rgba(16,28,40,.92)';
    var stroke = o.stroke || 'rgba(120,214,255,.26)';
    return '<path d="' + chamferPath(x, y, w, h, cut) + '" fill="' + fill + '" stroke="' + stroke + '" stroke-width="1"/>' +
      (o.brk === false ? '' :
        /* 四角括号 */
        '<g stroke="' + (o.brkCol || C.cyan) + '" stroke-width="1.4" opacity=".55">' +
          '<path d="M' + n(x + 10) + ' ' + n(y + 1) + ' L' + n(x + 1) + ' ' + n(y + 1) + ' L' + n(x + 1) + ' ' + n(y + 10) + '"/>' +
          '<path d="M' + n(x + w - 10) + ' ' + n(y + h - 1) + ' L' + n(x + w - 1) + ' ' + n(y + h - 1) + ' L' + n(x + w - 1) + ' ' + n(y + h - 10) + '"/>' +
        '</g>');
  }

  /* ---------- 数值条 ---------- */
  function statBar(x, y, w, label, val, pct, col) {
    var fillW = w * Math.max(0, Math.min(1, pct / 100));
    return [
      txt(x, y, label, { s: 11.5, c: C.faint, ls: .22 }),
      txt(x + w, y, String(val), { s: 14, c: C.white, f: F_NUM, a: 'end', ls: .04 }),
      '<rect x="' + n(x) + '" y="' + n(y + 9) + '" width="' + n(w) + '" height="6" fill="rgba(120,214,255,.09)"/>',
      '<rect x="' + n(x) + '" y="' + n(y + 9) + '" width="' + n(fillW) + '" height="6" fill="' + col + '"/>',
      '<rect x="' + n(x) + '" y="' + n(y + 9) + '" width="' + n(fillW) + '" height="2" fill="#fff" opacity=".3"/>'
    ].join('');
  }

  function chip(x, y, label, col, border) {
    var w = label.length * 12 + 26;
    return '<rect x="' + n(x) + '" y="' + n(y) + '" width="' + n(w) + '" height="26" fill="' + (border || 'rgba(120,214,255,.2)') + '" opacity=".5"/>' +
      '<rect x="' + n(x) + '" y="' + n(y) + '" width="' + n(w) + '" height="26" fill="none" stroke="' + (col || C.dim) + '" stroke-width="1" opacity=".5"/>' +
      txt(x + 13, y + 18, label, { s: 11.5, c: col || C.dim, ls: .12 }) +
      '<g>' + '</g>';
  }

  function chipWidth(label) { return label.length * 12 + 26; }

  /* ---------- 页眉 / 页脚 ---------- */
  function header(crumb, kind) {
    return [
      /* 标记 */
      '<path d="M64 34 L96 34 L96 66 L64 66 Z" fill="rgba(63,228,255,.14)" stroke="rgba(63,228,255,.42)" stroke-width="1"/>',
      txt(80, 58, '烽', { s: 19, c: C.cyan2, f: F_DISP, a: 'middle' }),
      txt(112, 50, '乱世烽火', { s: 19, c: C.white, f: F_DISP, ls: .28 }),
      txt(112, 66, kind, { s: 9.5, c: C.faint, f: F_NUM, ls: .3 }),
      /* 面包屑 */
      txt(1856, 50, crumb, { s: 11, c: C.faint, f: F_NUM, a: 'end', ls: .24 }),
      /* 分隔线 */
      '<path d="M64 88 L1856 88" stroke="rgba(120,214,255,.16)" stroke-width="1"/>'
    ].join('');
  }

  function footer(left, right) {
    return [
      '<path d="M64 1032 L1856 1032" stroke="rgba(120,214,255,.12)" stroke-width="1"/>',
      txt(64, 1054, left, { s: 10.5, c: C.faint, f: F_NUM, ls: .24 }),
      txt(1856, 1054, right, { s: 10.5, c: 'rgba(120,214,255,.5)', f: F_NUM, a: 'end', ls: .24 })
    ].join('');
  }

  /* ---------- 背景 ---------- */
  function backdrop() {
    return [
      '<defs>',
      '<radialGradient id="bg1" cx=".78" cy=".06" r=".62">',
        '<stop offset="0" stop-color="#145c82" stop-opacity=".30"/>',
        '<stop offset="1" stop-color="#145c82" stop-opacity="0"/>',
      '</radialGradient>',
      '<radialGradient id="bg2" cx=".08" cy=".94" r=".6">',
        '<stop offset="0" stop-color="#781e32" stop-opacity=".20"/>',
        '<stop offset="1" stop-color="#781e32" stop-opacity="0"/>',
      '</radialGradient>',
      '<pattern id="grid" width="64" height="64" patternUnits="userSpaceOnUse">',
        '<path d="M64 0 L0 0 0 64" fill="none" stroke="rgba(120,214,255,.055)" stroke-width="1"/>',
      '</pattern>',
      '<pattern id="hex" width="56" height="96" patternUnits="userSpaceOnUse">',
        '<path d="M28 0 L52 14 L52 42 L28 56 L4 42 L4 14 Z M28 48 L52 62 L52 90 L28 104 L4 90 L4 62 Z" fill="none" stroke="rgba(63,228,255,.5)" stroke-width="1"/>',
      '</pattern>',
      '</defs>',
      '<rect width="1920" height="1080" fill="url(#bg1)"/>',
      '<rect width="1920" height="1080" fill="url(#bg2)"/>',
      '<rect width="1920" height="1080" fill="url(#grid)"/>',
      '<rect width="1920" height="1080" fill="url(#hex)" opacity=".14"/>'
    ].join('');
  }

  /* ---------- 扫描线 / 暗角 ---------- */
  function overlays() {
    var scan = [];
    for (var y = 0; y < 1080; y += 3) {
      scan.push('<rect x="0" y="' + y + '" width="1920" height="1" fill="#000" opacity=".17"/>');
    }
    return '<g>' + scan.join('') + '</g>' +
      '<defs><radialGradient id="vig" cx=".5" cy=".48" r=".72">' +
        '<stop offset=".44" stop-color="#000" stop-opacity="0"/>' +
        '<stop offset="1" stop-color="#000" stop-opacity=".55"/>' +
      '</radialGradient></defs>' +
      '<rect width="1920" height="1080" fill="url(#vig)"/>';
  }

  /* ============================================================
     人物设计图
     ============================================================ */
  function heroSheet(h, total) {
    var out = [];
    out.push('<svg viewBox="0 0 1920 1080" width="1920" height="1080" xmlns="http://www.w3.org/2000/svg">');
    out.push('<rect width="1920" height="1080" fill="#04060a"/>');
    out.push(backdrop());

    /* 角色背后的大编号 */
    out.push(txt(1770, 430, h.no, { s: 460, c: 'none', f: F_NUM, a: 'end', op: .1 }));

    /* 舞台：立绘（560×940 原始比例，放在左栏与右栏之间） */
    out.push(embed(HeroKit.render(h.config), 596, 96, 560, 940));

    /* ---- 左栏 ---- */
    var L = 84;
    out.push(txt(L, 168, 'CHARACTER / ' + h.no, { s: 11.5, c: C.cyan, f: F_NUM, ls: .34 }));
    out.push('<path d="M' + L + ' 178 L' + (L + 30) + ' 178" stroke="' + C.cyan + '" stroke-width="1"/>');
    /* 名字 */
    out.push(txt(L, 262, h.name, { s: 88, c: C.white, f: F_DISP, ls: .06, w: 'bold' }));
    out.push(txt(L, 296, h.en + ' · ' + h.title, { s: 13, c: C.faint, f: F_NUM, ls: .42 }));

    /* 标签 */
    var tx = L;
    h.tags.forEach(function (t) {
      var col = t[1] === 'rd' ? C.red2 : t[1] === 'gd' ? C.gold2 : t[1] === 'vi' ? C.violet2 : C.cyan2;
      out.push(chip(tx, 320, t[0], col));
      tx += chipWidth(t[0]) + 9;
    });

    /* 数值 */
    var sy = 392;
    h.stats.forEach(function (s) {
      var col = s[3] === 'rd' ? 'url(#barRed)' : 'url(#barCyan)';
      out.push(statBar(L, sy, 400, s[0], s[1], s[2], col));
      sy += 46;
    });
    out.push('<defs>' +
      '<linearGradient id="barCyan" x1="0" y1="0" x2="1" y2="0">' +
        '<stop offset="0" stop-color="#0a7f9e"/><stop offset="1" stop-color="#3fe4ff"/></linearGradient>' +
      '<linearGradient id="barRed" x1="0" y1="0" x2="1" y2="0">' +
        '<stop offset="0" stop-color="#a81f2e"/><stop offset="1" stop-color="#ff4d5e"/></linearGradient>' +
      '</defs>');

    /* 配色 */
    out.push(txt(L, 556, 'COLOR / 配色', { s: 10, c: C.faint, f: F_NUM, ls: .3 }));
    h.palette.forEach(function (p, i) {
      var x = L + i * 62;
      out.push('<path d="' + chamferPath(x, 570, 54, 54, 8) + '" fill="' + p[0] + '"/>');
      out.push(txt(x + 27, 640, p[1], { s: 8, c: C.faint, f: F_NUM, a: 'middle', ls: .04 }));
    });

    /* 比例 */
    out.push(txt(L, 700, 'PROPORTION / 比例', { s: 10, c: C.faint, f: F_NUM, ls: .3 }));
    h.proportion.forEach(function (p, i) {
      var x = L + i * 132;
      out.push(txt(x, 726, p[0], { s: 9, c: C.faint, f: F_NUM, ls: .24 }));
      out.push(txt(x, 754, p[1], { s: 21, c: p[2] === 'gd' ? C.gold : C.white, f: F_NUM, ls: .02 }));
    });

    /* 底部：属性说明 + 队伍定位（填补左栏下半空白） */
    out.push(panel(L, 800, 400, 186, { fill: 'rgba(8,14,21,.7)', brk: false }));
    out.push(txt(L + 22, 830, 'ROLE / 队伍定位', { s: 10, c: C.faint, f: F_NUM, ls: .3 }));
    out.push(txt(L + 22, 862, h.role, { s: 18, c: C.white, f: F_DISP, ls: .1 }));
    out.push(txt(L + 22, 890, h.element + ' 属性 · ' + h.title, { s: 12, c: C.dim, ls: .06 }));
    out.push('<path d="M' + (L + 22) + ' 906 L' + (L + 378) + ' 906" stroke="rgba(120,214,255,.14)" stroke-width="1"/>');
    out.push(txt(L + 22, 930, '读图顺序', { s: 10, c: C.faint, f: F_NUM, ls: .26 }));
    out.push(txt(L + 22, 954, '剪影 → 主色 → 三点识别 → 武器', { s: 12, c: C.dim, ls: .04 }));
    out.push(txt(L + 22, 976, '远距离先看轮廓，近距离再看材质。', { s: 11, c: C.faint, ls: .03 }));

    /* ---- 右栏 ---- */
    var RX = 1176, RW = 680;

    /* 武器 */
    var wy = 118, wh = 168;
    out.push(panel(RX, wy, RW, wh));
    out.push(txt(RX + 28, wy + 34, 'WEAPON / 武器', { s: 10.5, c: C.cyan, f: F_NUM, ls: .3 }));
    out.push(txt(RX + 28, wy + 72, h.weapon.name, { s: 26, c: C.white, f: F_DISP, ls: .06, w: 'bold' }));
    out.push(txt(RX + RW - 28, wy + 70, h.weapon.rarity, { s: 11, c: C.gold, f: F_NUM, a: 'end', ls: .2 }));
    out.push(txt(RX + 28, wy + 100, h.weapon.desc, { s: 12, c: C.faint, ls: .04 }));
    h.weapon.specs.forEach(function (s, i) {
      var x = RX + 28 + i * 210;
      out.push(txt(x, wy + 132, s[0], { s: 9, c: C.faint, f: F_NUM, ls: .22 }));
      out.push(txt(x, wy + 156, s[1], { s: 20, c: s[2] === 'gd' ? C.gold : C.white, f: F_NUM, ls: .02 }));
    });

    /* 技能 */
    var ky = wy + wh + 16, kh = 62 + h.skills.length * 46;
    out.push(panel(RX, ky, RW, kh));
    out.push(txt(RX + 28, ky + 34, 'SKILL / 技能组', { s: 10.5, c: C.cyan, f: F_NUM, ls: .3 }));
    h.skills.forEach(function (s, i) {
      var y = ky + 52 + i * 46;
      var isUlt = s[4];
      /* 键位 */
      out.push('<path d="M' + (RX + 28) + ' ' + y + ' L' + (RX + 56) + ' ' + (y + 6) + ' L' + (RX + 56) + ' ' + (y + 34) +
        ' L' + (RX + 28) + ' ' + (y + 40) + ' L' + (RX + 20) + ' ' + (y + 20) + ' Z" fill="' +
        (isUlt ? C.gold : 'rgba(63,228,255,.1)') + '" stroke="' + (isUlt ? C.gold2 : 'rgba(63,228,255,.42)') + '" stroke-width="1"/>');
      out.push(txt(RX + 40, y + 28, s[0], { s: 13, c: isUlt ? '#2a1a00' : C.cyan2, f: F_NUM, a: 'middle' }));
      out.push(txt(RX + 76, y + 18, s[1], { s: 15, c: C.white, f: F_DISP, ls: .1 }));
      out.push(txt(RX + 76, y + 36, s[2], { s: 10.5, c: C.faint, ls: .03 }));
      out.push(txt(RX + RW - 28, y + 26, s[3], { s: 11.5, c: C.cyan, f: F_NUM, a: 'end', ls: .06 }));
    });

    /* 造型要点 */
    var ny = ky + kh + 16, nh = 60 + h.notes.length * 34;
    out.push(panel(RX, ny, RW, nh, { fill: 'rgba(8,14,21,.85)', brkCol: 'rgba(120,214,255,.4)' }));
    out.push(txt(RX + 28, ny + 32, 'DESIGN NOTE / 造型要点', { s: 10.5, c: C.faint, f: F_NUM, ls: .3 }));
    h.notes.forEach(function (note, i) {
      var y = ny + 56 + i * 34;
      out.push(txt(RX + 28, y, '0' + (i + 1), { s: 11, c: C.cyan, f: F_NUM, ls: .1 }));
      out.push(txt(RX + 56, y, note[0] + '：', { s: 12, c: C.white, ls: .04, w: 'bold' }));
      out.push(txt(RX + 56 + note[0].length * 12 + 14, y, note[1], { s: 12, c: C.dim, ls: .03 }));
    });

    out.push(header('CHARACTER / ' + h.no + ' ' + h.name + ' / ' + h.en, 'CHARACTER DESIGN · 人物设计'));
    out.push(footer('乱世烽火 · 人物设计图 · ' + h.name,
      'SHEET ' + h.no + ' / 0' + total + ' · 1920 × 1080 · V2.0'));
    out.push(overlays());
    out.push('</svg>');
    return out.join('');
  }

  /* ============================================================
     场景设计图
     ============================================================ */
  function sceneSheet(s, total) {
    var out = [];
    out.push('<svg viewBox="0 0 1920 1080" width="1920" height="1080" xmlns="http://www.w3.org/2000/svg">');
    /* 场景画面铺满（子图 viewBox 1920×1080） */
    out.push(embed(SceneKit.render(s), 0, 0, 1920, 1080));
    /* 压暗上下，保证文字可读 */
    out.push('<defs>' +
      '<linearGradient id="scTop" x1="0" y1="0" x2="0" y2="1">' +
        '<stop offset="0" stop-color="#04060a" stop-opacity=".88"/>' +
        '<stop offset=".6" stop-color="#04060a" stop-opacity=".35"/>' +
        '<stop offset="1" stop-color="#04060a" stop-opacity="0"/></linearGradient>' +
      '<linearGradient id="scBot" x1="0" y1="1" x2="0" y2="0">' +
        '<stop offset="0" stop-color="#04060a" stop-opacity=".92"/>' +
        '<stop offset=".55" stop-color="#04060a" stop-opacity=".42"/>' +
        '<stop offset="1" stop-color="#04060a" stop-opacity="0"/></linearGradient>' +
      '</defs>');
    out.push('<rect x="0" y="0" width="1920" height="260" fill="url(#scTop)"/>');
    out.push('<rect x="0" y="800" width="1920" height="280" fill="url(#scBot)"/>');

    /* 标题 */
    var L = 84;
    out.push(txt(L, 152, 'SCENE / ' + s.no, { s: 11.5, c: C.cyan, f: F_NUM, ls: .34 }));
    out.push('<path d="M' + L + ' 162 L' + (L + 30) + ' 162" stroke="' + C.cyan + '" stroke-width="1"/>');
    out.push(txt(L, 244, s.name, { s: 74, c: C.white, f: F_DISP, ls: .1, w: 'bold' }));
    out.push(txt(L, 276, s.en + ' · ' + s.subEn, { s: 12.5, c: C.faint, f: F_NUM, ls: .42 }));

    /* 描述 */
    var words = s.desc.replace(/，/g, '，​').replace(/。/g, '。​');
    /* 简易按宽度折行 */
    var lines = [], cur = '', maxW = 500;
    for (var i = 0; i < s.desc.length; i++) {
      cur += s.desc[i];
      if (cur.length * 13.5 > maxW || /[。；]/.test(s.desc[i])) {
        lines.push(cur); cur = '';
      }
    }
    if (cur) lines.push(cur);
    lines.slice(0, 4).forEach(function (ln, i) {
      out.push(txt(L, 320 + i * 26, ln, { s: 13, c: C.dim, ls: .04 }));
    });

    /* 右上标签 */
    var tagY = 126;
    s.tags.forEach(function (t) {
      var col = t[1] === 'rd' ? C.red2 : t[1] === 'gd' ? C.gold2 : t[1] === 'vi' ? C.violet2 : C.cyan2;
      var w = chipWidth(t[0]);
      out.push(chip(1856 - w, tagY, t[0], col));
      tagY += 34;
    });

    /* 底部三张卡片 */
    var cy = 838, ch = 128, cw = 392, gap = 16;
    s.cards.forEach(function (c, i) {
      var x = L + i * (cw + gap);
      out.push(panel(x, cy, cw, ch, { fill: 'rgba(8,14,21,.86)' }));
      out.push(txt(x + 24, cy + 34, c[0], { s: 9.5, c: C.cyan, f: F_NUM, ls: .28 }));
      out.push(txt(x + 24, cy + 64, c[1], { s: 17, c: C.white, f: F_DISP, ls: .1 }));
      /* 卡片说明折行 */
      var cl = [], cc = '';
      for (var k = 0; k < c[2].length; k++) {
        cc += c[2][k];
        if (cc.length * 11 > cw - 48) { cl.push(cc); cc = ''; }
      }
      if (cc) cl.push(cc);
      cl.slice(0, 3).forEach(function (ln, k) {
        out.push(txt(x + 24, cy + 90 + k * 18, ln, { s: 10.5, c: C.faint, ls: .03 }));
      });
    });

    /* 色板 */
    out.push(txt(1856, 1000, 'PALETTE', { s: 9, c: C.faint, f: F_NUM, a: 'end', ls: .3 }));
    s.palette.forEach(function (p, i) {
      var x = 1856 - (s.palette.length - i) * 46;
      out.push('<path d="' + chamferPath(x, 1008, 40, 40, 7) + '" fill="' + p + '"/>');
    });

    out.push(header('SCENE / ' + s.no + ' ' + s.name + ' / ' + s.en, 'SCENE DESIGN · 场景设计'));
    out.push(footer('乱世烽火 · 场景设计图 · ' + s.name,
      'SCENE ' + s.no + ' / 0' + total + ' · 1920 × 1080 · V2.0'));
    out.push(overlays());
    out.push('</svg>');
    return out.join('');
  }

  global.SheetKit = {
    hero: heroSheet,
    scene: sceneSheet,
    colors: C
  };
})(window);
