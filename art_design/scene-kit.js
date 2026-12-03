/* ============================================================
   乱世烽火 · SCENE KIT  v2
   场景概念图生成器（分层：天 → 远山 → 中景建筑 → 地面 → 前景）

   v1 的问题：山是三角形、房是矩形加三角顶、地是几条直线，
   整张图是色块剪贴画。v2 改为：

   1. 山脊：真实起伏的脊线（多峰、有缓有陡），三层空气透视
   2. 建筑：中式飞檐（檐角起翘）、瓦垄、斗拱、城墙垛口、砖缝
   3. 地面：透视网格（水平线近疏远密 + 放射线收敛到灭点）+ 砂石纹理
   4. 光照：统一的暖/冷主光 + 逆光轮廓 + 大气雾层
   ============================================================ */
(function (global) {
  'use strict';

  var W = 1920, H = 1080;
  var _uid = 0;

  function n(v) { return Math.round(v * 10) / 10; }

  function svg(inner) {
    return '<svg viewBox="0 0 ' + W + ' ' + H + '" fill="none" preserveAspectRatio="none" xmlns="http://www.w3.org/2000/svg">' + inner + '</svg>';
  }

  /* ---------- 折线 / 多边形 ---------- */
  function poly(pts, close) {
    var d = 'M' + n(pts[0][0]) + ' ' + n(pts[0][1]);
    for (var i = 1; i < pts.length; i++) d += ' L' + n(pts[i][0]) + ' ' + n(pts[i][1]);
    return d + (close ? ' Z' : '');
  }

  /* ---------- 山脊：把顶点串成一条有厚度的山体 ---------- */
  function ridge(pts, baseY, fill, opacity) {
    var all = pts.concat([[W, baseY], [0, baseY]]);
    return '<path d="' + poly(all, true) + '" fill="' + fill + '"' +
      (opacity != null ? ' opacity="' + opacity + '"' : '') + '/>';
  }

  /* ---------- 山脊高光边（受光的一侧） ---------- */
  function ridgeEdge(pts, stroke, w, opacity) {
    return '<path d="' + poly(pts) + '" stroke="' + stroke + '" stroke-width="' + w +
      '" opacity="' + opacity + '" fill="none" stroke-linejoin="round"/>';
  }

  /* ---------- 中式屋顶：飞檐起翘 + 瓦垄 ---------- */
  /* cx 中心，topY 正脊高度，halfW 半宽，h 屋顶高，o: {body, tile, edge, ridgeCol, lift} */
  function roof(cx, topY, halfW, h, o) {
    var lift = o.lift == null ? 16 : o.lift;
    var eaveY = topY + h;
    var ridgeHalf = halfW * .40;
    var out = [];

    /* 屋顶主体：正脊 → 两侧斜下 → 檐角起翘 */
    var body = [
      [cx - halfW - 6, eaveY - lift],                 /* 左檐角（翘起） */
      [cx - halfW * .74, eaveY - lift * .28],
      [cx - ridgeHalf, topY],
      [cx + ridgeHalf, topY],
      [cx + halfW * .74, eaveY - lift * .28],
      [cx + halfW + 6, eaveY - lift]                  /* 右檐角 */
    ];
    out.push('<path d="' + poly(body, true) + '" fill="' + o.body + '"/>');

    /* 檐口厚度：沿檐线一条深色带 */
    out.push('<path d="M' + n(cx - halfW - 6) + ' ' + n(eaveY - lift) +
      ' Q' + n(cx) + ' ' + n(eaveY + lift * .55) + ' ' + n(cx + halfW + 6) + ' ' + n(eaveY - lift) +
      ' L' + n(cx + halfW + 2) + ' ' + n(eaveY - lift + 10) +
      ' Q' + n(cx) + ' ' + n(eaveY + lift * .55 + 10) + ' ' + n(cx - halfW - 2) + ' ' + n(eaveY - lift + 10) + ' Z" fill="' + o.edge + '"/>');

    /* 瓦垄：从正脊向两侧放射的细线 */
    var tiles = [];
    for (var i = 1; i <= 9; i++) {
      var t = i / 10;
      var xTop = cx - ridgeHalf + ridgeHalf * 2 * t;
      var xBot = cx - halfW * .74 + (halfW * 1.48) * t;
      tiles.push('<path d="M' + n(xTop) + ' ' + n(topY + 4) + ' L' + n(xBot) + ' ' + n(eaveY - lift * .34) + '"/>');
    }
    out.push('<g stroke="' + o.tile + '" stroke-width="1.6" opacity=".5">' + tiles.join('') + '</g>');

    /* 正脊：一条厚脊 + 两端鸱吻 */
    out.push('<path d="M' + n(cx - ridgeHalf - 10) + ' ' + n(topY) + ' L' + n(cx + ridgeHalf + 10) + ' ' + n(topY) +
      '" stroke="' + (o.ridgeCol || o.edge) + '" stroke-width="7" stroke-linecap="square"/>');
    out.push('<path d="M' + n(cx - ridgeHalf - 14) + ' ' + n(topY - 4) + ' L' + n(cx - ridgeHalf - 6) + ' ' + n(topY - 14) +
      ' L' + n(cx - ridgeHalf + 2) + ' ' + n(topY - 4) + ' Z" fill="' + (o.ridgeCol || o.edge) + '"/>');
    out.push('<path d="M' + n(cx + ridgeHalf + 14) + ' ' + n(topY - 4) + ' L' + n(cx + ridgeHalf + 6) + ' ' + n(topY - 14) +
      ' L' + n(cx + ridgeHalf - 2) + ' ' + n(topY - 4) + ' Z" fill="' + (o.ridgeCol || o.edge) + '"/>');

    /* 受光面（左上） */
    out.push('<path d="M' + n(cx - ridgeHalf) + ' ' + n(topY) + ' L' + n(cx - halfW * .74) + ' ' + n(eaveY - lift * .28) +
      ' L' + n(cx - halfW * .30) + ' ' + n(eaveY - lift * .28) + ' L' + n(cx - ridgeHalf * .2) + ' ' + n(topY) + ' Z" fill="#ffffff" opacity=".06"/>');

    return out.join('');
  }

  /* ---------- 城墙：墙体 + 砖缝 + 垛口 ---------- */
  function wall(x0, x1, topY, botY, o) {
    var out = [];
    out.push('<path d="M' + x0 + ' ' + topY + ' L' + x1 + ' ' + topY + ' L' + x1 + ' ' + botY + ' L' + x0 + ' ' + botY + ' Z" fill="' + o.body + '"/>');
    /* 砖缝 */
    var lines = [];
    var rows = Math.max(2, Math.round((botY - topY) / 26));
    for (var r = 1; r < rows; r++) {
      var y = topY + (botY - topY) * r / rows;
      lines.push('M' + x0 + ' ' + n(y) + ' L' + x1 + ' ' + n(y));
    }
    for (var c = 0; c < (x1 - x0) / 46; c++) {
      var x = x0 + c * 46 + (c % 2 ? 23 : 0);
      for (var r2 = 0; r2 < rows; r2++) {
        var ya = topY + (botY - topY) * r2 / rows;
        var yb = topY + (botY - topY) * (r2 + 1) / rows;
        lines.push('M' + n(x) + ' ' + n(ya) + ' L' + n(x) + ' ' + n(yb));
      }
    }
    out.push('<g stroke="' + o.brick + '" stroke-width="1" opacity=".35">' + lines.join('') + '</g>');
    /* 顶部受光 / 底部压暗 */
    out.push('<path d="M' + x0 + ' ' + topY + ' L' + x1 + ' ' + topY + ' L' + x1 + ' ' + (topY + 26) + ' L' + x0 + ' ' + (topY + 26) + ' Z" fill="' + o.hi + '" opacity=".10"/>');
    out.push('<path d="M' + x0 + ' ' + (botY - 40) + ' L' + x1 + ' ' + (botY - 40) + ' L' + x1 + ' ' + botY + ' L' + x0 + ' ' + botY + ' Z" fill="#000" opacity=".35"/>');
    return out.join('');
  }

  /* ---------- 垛口 ---------- */
  function merlons(x0, x1, y, h, w, gap, fill) {
    var out = [];
    for (var x = x0; x + w <= x1; x += w + gap) {
      out.push('<path d="M' + x + ' ' + y + ' L' + (x + w) + ' ' + y + ' L' + (x + w) + ' ' + (y - h) + ' L' + x + ' ' + (y - h) + ' Z" fill="' + fill + '"/>');
      /* 顶部高光 */
      out.push('<path d="M' + x + ' ' + (y - h) + ' L' + (x + w) + ' ' + (y - h) + '" stroke="#ffffff" stroke-width="1.4" opacity=".12"/>');
    }
    return out.join('');
  }

  /* ---------- 地面透视网格 ---------- */
  function groundGrid(y0, y1, vpx, color, op) {
    var out = [];
    var horiz = [];
    for (var i = 0; i <= 9; i++) {
      var t = i / 9;
      var y = y0 + (y1 - y0) * Math.pow(t, 2.05);
      horiz.push('M0 ' + n(y) + ' L' + W + ' ' + n(y));
    }
    var rad = [];
    for (var k = -9; k <= 9; k++) {
      rad.push('M' + vpx + ' ' + n(y0) + ' L' + n(vpx + k * 260) + ' ' + y1);
    }
    out.push('<g stroke="' + color + '" stroke-width="1" opacity="' + (op || .1) + '">' + horiz.join('') + '</g>');
    out.push('<g stroke="' + color + '" stroke-width="1" opacity="' + (op || .1) * .7 + '">' + rad.join('') + '</g>');
    return out.join('');
  }

  /* ---------- 地面砂石纹理 ---------- */
  function groundTexture(y0, y1, color, count) {
    var out = [];
    for (var i = 0; i < count; i++) {
      var t = (i * 37 % 100) / 100;
      var y = y0 + (y1 - y0) * t * t;
      var x = (i * 173 % 1920);
      var w = 12 + (i % 7) * 14;
      var op = .05 + (i % 5) * .02;
      out.push('<path d="M' + n(x) + ' ' + n(y) + ' L' + n(x + w) + ' ' + n(y) + '" stroke="' + color +
        '" stroke-width="' + (1 + (i % 3)) + '" opacity="' + op + '" stroke-linecap="round"/>');
    }
    return out.join('');
  }

  /* ---------- 雾带 ---------- */
  function fogBand(y, h, color, op) {
    return '<rect x="0" y="' + y + '" width="' + W + '" height="' + h + '" fill="' + color + '" opacity="' + op + '"/>';
  }

  /* ---------- 暗角 ---------- */
  function vignette(uid, strength) {
    return '<rect width="' + W + '" height="' + H + '" fill="url(#' + uid + '-vig)" opacity="' + (strength || 1) + '"/>';
  }

  /* ---------- 士兵剪影 ---------- */
  function soldier(x, y, s, col, op) {
    var out = [];
    /* 腿 */
    out.push('<path d="M' + n(x - 4 * s) + ' ' + n(y) + ' L' + n(x - 3 * s) + ' ' + n(y - 26 * s) +
      ' L' + n(x + 3 * s) + ' ' + n(y - 26 * s) + ' L' + n(x + 4 * s) + ' ' + n(y) + ' Z" fill="' + col + '"/>');
    /* 躯干 */
    out.push('<path d="M' + n(x - 9 * s) + ' ' + n(y - 24 * s) + ' L' + n(x - 7 * s) + ' ' + n(y - 54 * s) +
      ' L' + n(x + 7 * s) + ' ' + n(y - 54 * s) + ' L' + n(x + 9 * s) + ' ' + n(y - 24 * s) + ' Z" fill="' + col + '"/>');
    /* 头 */
    out.push('<circle cx="' + n(x) + '" cy="' + n(y - 60 * s) + '" r="' + n(6 * s) + '" fill="' + col + '"/>');
    /* 头盔 */
    out.push('<path d="M' + n(x - 7 * s) + ' ' + n(y - 62 * s) + ' L' + n(x) + ' ' + n(y - 70 * s) +
      ' L' + n(x + 7 * s) + ' ' + n(y - 62 * s) + ' Z" fill="' + col + '"/>');
    /* 长矛 */
    out.push('<path d="M' + n(x + 11 * s) + ' ' + n(y) + ' L' + n(x + 13 * s) + ' ' + n(y - 96 * s) +
      '" stroke="' + col + '" stroke-width="' + n(2.4 * s) + '"/>');
    out.push('<path d="M' + n(x + 13 * s) + ' ' + n(y - 96 * s) + ' L' + n(x + 9 * s) + ' ' + n(y - 108 * s) +
      ' L' + n(x + 13 * s) + ' ' + n(y - 104 * s) + ' L' + n(x + 17 * s) + ' ' + n(y - 108 * s) + ' Z" fill="' + col + '"/>');
    return '<g opacity="' + (op == null ? .85 : op) + '">' + out.join('') + '</g>';
  }

  /* ---------- 火焰舌（可指定「分叉」与「摆动」，避免千篇一律） ---------- */
  function flame(x, y, w, h, col, op, lean, fork) {
    var hw = w / 2, lx = lean || 0, tx = x + lx;
    var f = fork || 0;
    return '<path d="M' + n(x - hw) + ' ' + n(y) +
      ' C' + n(x - hw) + ' ' + n(y - h * .22) + ' ' + n(x - hw * .94) + ' ' + n(y - h * .44) + ' ' + n(x - hw * .58) + ' ' + n(y - h * .60) +
      ' C' + n(x - hw * .30) + ' ' + n(y - h * .72) + ' ' + n(x - hw * .18 + f) + ' ' + n(y - h * .80) + ' ' + n(tx - hw * .10 + f) + ' ' + n(y - h * .88) +
      ' C' + n(tx - hw * .02 + f) + ' ' + n(y - h * .93) + ' ' + n(tx - hw * .04) + ' ' + n(y - h * .97) + ' ' + n(tx) + ' ' + n(y - h) +
      ' C' + n(tx + hw * .10) + ' ' + n(y - h * .93) + ' ' + n(x + hw * .26 + f * .4) + ' ' + n(y - h * .84) + ' ' + n(x + hw * .48) + ' ' + n(y - h * .62) +
      ' C' + n(x + hw * .78) + ' ' + n(y - h * .44) + ' ' + n(x + hw * .92) + ' ' + n(y - h * .22) + ' ' + n(x + hw) + ' ' + n(y) + ' Z" fill="' + col +
      '" opacity="' + (op == null ? .85 : op) + '"/>';
  }

  function flameStack(x, y, w, h, outer, mid, core) {
    var hw = w / 2;
    return [
      flame(x - hw * .46, y, w * .44, h * .46, outer, .34, -hw * .16, hw * .05),
      flame(x + hw * .44, y, w * .40, h * .40, outer, .34, hw * .16, -hw * .05),
      flame(x - hw * .16, y, w * .46, h * .66, outer, .38, -hw * .10, hw * .04),
      flame(x + hw * .14, y, w * .38, h * .56, outer, .36, hw * .08, -hw * .04),
      flame(x + hw * .04, y, w * .52, h, outer, .28, -hw * .02, hw * .07),
      flame(x + hw * .02, y, w * .32, h * .62, mid || outer, .76, -hw * .06, hw * .03),
      flame(x - hw * .22, y, w * .21, h * .38, mid || outer, .66, -hw * .02, 0),
      flame(x + hw * .05, y, w * .16, h * .32, core || '#fff2c0', .9, 0, 0)
    ].join('');
  }

  /* ---------- 烟柱：径向渐变雾团（柔和，无环纹） ---------- */
  function smokeDefs(uid, col) {
    return '<radialGradient id="' + uid + '-smoke" cx=".5" cy=".5" r=".5">' +
      '<stop offset="0" stop-color="' + col + '" stop-opacity=".9"/>' +
      '<stop offset=".45" stop-color="' + col + '" stop-opacity=".5"/>' +
      '<stop offset=".78" stop-color="' + col + '" stop-opacity=".16"/>' +
      '<stop offset="1" stop-color="' + col + '" stop-opacity="0"/>' +
      '</radialGradient>';
  }

  function smoke(x, y, w, h, gradId, op) {
    var o = op == null ? .32 : op;
    var puffs = [
      [0, -.12, .52, .22],
      [-.19, -.42, .44, .25],
      [.15, -.70, .36, .23],
      [.03, -.92, .24, .17],
      [-.06, -.60, .30, .18]
    ];
    return '<g opacity="' + o + '">' + puffs.map(function (p) {
      return '<ellipse cx="' + n(x + w * p[0]) + '" cy="' + n(y + h * p[1]) +
        '" rx="' + n(w * p[2]) + '" ry="' + n(h * p[3]) + '" fill="url(#' + gradId + ')"/>';
    }).join('') + '</g>';
  }

  function embers(list, col) {
    return '<g fill="' + col + '">' + list.map(function (p) {
      return '<circle cx="' + p[0] + '" cy="' + p[1] + '" r="' + p[2] + '" opacity="' + p[3] + '"/>';
    }).join('') + '</g>';
  }

  /* ============================================================
     场景 1 · 虎牢关（黄昏攻城）
     构图：城楼为竖向主视觉，占画面中右 2/5；
          前景用攻城器械的大剪影压住下缘，制造纵深。
     ============================================================ */
  function hulao(uid) {
    var u = uid;
    var WALL_TOP = 612, WALL_BOT = 828;
    return [
      '<defs>',
      '<linearGradient id="' + u + '-sky" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#060e17"/><stop offset=".22" stop-color="#0d2637"/>',
        '<stop offset=".44" stop-color="#28495a"/><stop offset=".60" stop-color="#6e5648"/>',
        '<stop offset=".72" stop-color="#c4804a"/><stop offset=".82" stop-color="#8a4a2a"/>',
        '<stop offset="1" stop-color="#150e0c"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-sun" cx=".5" cy=".5" r=".5">',
        '<stop offset="0" stop-color="#ffeac4" stop-opacity=".95"/>',
        '<stop offset=".22" stop-color="#ffbe78" stop-opacity=".6"/>',
        '<stop offset=".55" stop-color="#ff7a34" stop-opacity=".22"/>',
        '<stop offset="1" stop-color="#ff5a2a" stop-opacity="0"/>',
      '</radialGradient>',
      '<linearGradient id="' + u + '-mtn1" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#33505e"/><stop offset="1" stop-color="#1a2c36"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-mtn2" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#16272f"/><stop offset="1" stop-color="#0a141a"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-wall" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#414a54"/><stop offset=".35" stop-color="#232b33"/><stop offset="1" stop-color="#0b0f13"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-grd" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#4a3826"/><stop offset=".14" stop-color="#2e2418"/>',
        '<stop offset=".46" stop-color="#1c1712"/><stop offset="1" stop-color="#0c0a0c"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-beam" x1="0" y1="0" x2="1" y2="1">',
        '<stop offset="0" stop-color="#ffdca8" stop-opacity=".24"/>',
        '<stop offset="1" stop-color="#ffdca8" stop-opacity="0"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-vig" cx=".5" cy=".44" r=".68">',
        '<stop offset=".34" stop-color="#000" stop-opacity="0"/>',
        '<stop offset="1" stop-color="#000" stop-opacity=".82"/>',
      '</radialGradient>',
      '<filter id="__smoke__" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="24"/></filter>',
      '</defs>',

      '<rect width="1920" height="1080" fill="url(#' + u + '-sky)"/>',
      /* 星 */
      '<g fill="#cfe8ff" opacity=".42">',
        '<circle cx="180" cy="80" r="1.4"/><circle cx="392" cy="56" r="1"/>',
        '<circle cx="640" cy="104" r="1.2"/><circle cx="900" cy="66" r="1"/>',
        '<circle cx="1180" cy="88" r="1.3"/><circle cx="1440" cy="48" r="1"/>',
        '<circle cx="1700" cy="100" r="1.2"/><circle cx="286" cy="152" r=".9"/>',
        '<circle cx="1540" cy="156" r=".9"/></g>',
      /* 落日光晕（在城楼右后方） */
      '<circle cx="1420" cy="452" r="360" fill="url(#' + u + '-sun)" opacity=".85"/>',
      '<circle cx="1420" cy="452" r="76" fill="#ffe4b8" opacity=".55"/>',
      /* 云：横向暖带，越靠太阳越亮 */
      '<g opacity=".2">',
        '<ellipse cx="620" cy="268" rx="540" ry="8" fill="#e8c8a8"/>',
        '<ellipse cx="1480" cy="222" rx="450" ry="6" fill="#f0d8b8"/>',
        '<ellipse cx="1080" cy="336" rx="640" ry="9" fill="#f4d8b4"/>',
        '<ellipse cx="360" cy="182" rx="330" ry="5" fill="#d0b098"/>',
      '</g>',
      '<g opacity=".12">',
        '<ellipse cx="920" cy="396" rx="720" ry="11" fill="#ffe8d0"/>',
        '<ellipse cx="1640" cy="378" rx="450" ry="7" fill="#ffe8d0"/>',
      '</g>',

      /* ---- 远山（三层） ---- */
      ridge([[0, 500], [130, 424], [250, 462], [356, 392], [470, 448], [566, 404], [700, 478], [820, 428],
        [940, 492], [1060, 436], [1200, 480], [1340, 416], [1480, 470], [1620, 428], [1760, 480], [1920, 446]], 640, 'url(#' + u + '-mtn1)', .72),
      ridgeEdge([[0, 500], [130, 424], [250, 462], [356, 392], [470, 448], [566, 404], [700, 478], [820, 428],
        [940, 492], [1060, 436], [1200, 480], [1340, 416], [1480, 470], [1620, 428], [1760, 480], [1920, 446]], '#a8c8d8', 1.4, .28),
      ridge([[0, 566], [180, 486], [330, 540], [470, 476], [620, 554], [760, 502], [900, 568], [1060, 506],
        [1220, 560], [1380, 496], [1540, 558], [1700, 506], [1920, 566]], 700, 'url(#' + u + '-mtn2)', .9),
      ridge([[0, 624], [220, 574], [420, 618], [600, 572], [800, 622], [1000, 580], [1200, 626],
        [1400, 584], [1620, 628], [1820, 584], [1920, 612]], 760, '#050b10', .95),

      /* ---- 城墙（右侧延伸，透视收窄） ---- */
      wall(760, 1920, WALL_TOP, WALL_BOT, { body: 'url(#' + u + '-wall)', brick: '#03060a', hi: '#d0e4f0' }),
      merlons(760, 1920, WALL_TOP, 34, 58, 36, '#39434e'),
      '<path d="M760 612 L1920 612 L1920 626 L760 626 Z" fill="#cfe4f0" opacity=".22"/>',
      /* 城墙在地面上的投影 */
      '<path d="M760 828 L1920 828 L1920 890 L700 900 Z" fill="#000" opacity=".42"/>',

      /* ---- 城门洞（贴着地面往下延伸，暗示可通行） ---- */
      '<path d="M1230 860 L1230 690 C1230 656 1256 634 1298 634 C1340 634 1366 656 1366 690 L1366 860 Z" fill="#04060a"/>',
      '<path d="M1248 860 L1248 694 C1248 670 1266 654 1298 654 C1330 654 1348 670 1348 694 L1348 860 Z" fill="#010203"/>',
      '<g fill="#5a4028" opacity=".9">',
        '<circle cx="1266" cy="712" r="3.6"/><circle cx="1298" cy="712" r="3.6"/><circle cx="1330" cy="712" r="3.6"/>',
        '<circle cx="1266" cy="758" r="3.6"/><circle cx="1298" cy="758" r="3.6"/><circle cx="1330" cy="758" r="3.6"/>',
      '</g>',
      '<path d="M1260 828 L1260 698 C1260 678 1274 664 1298 664 C1322 664 1336 678 1336 698 L1336 828 Z" fill="#ff9a3a" opacity=".2"/>',

      /* ---- 城楼：三层，占据 300–640 的竖向空间 ---- */
      /* 底层墙体 */
      '<path d="M1122 640 L1474 640 L1474 828 L1122 828 Z" fill="#141a21"/>',
      '<g fill="#070b10">',
        '<rect x="1132" y="640" width="18" height="188"/><rect x="1446" y="640" width="18" height="188"/>',
        '<rect x="1214" y="640" width="14" height="188"/><rect x="1368" y="640" width="14" height="188"/>',
      '</g>',
      /* 底层窗 */
      '<g fill="#ffa845" opacity=".9">',
        '<rect x="1164" y="678" width="30" height="40"/><rect x="1400" y="678" width="30" height="40"/>',
      '</g>',
      '<g fill="#ffe0a8" opacity=".65">',
        '<rect x="1164" y="678" width="30" height="12"/><rect x="1400" y="678" width="30" height="12"/>',
      '</g>',
      '<g stroke="#060a0e" stroke-width="2.6" fill="none">',
        '<rect x="1164" y="678" width="30" height="40"/><rect x="1400" y="678" width="30" height="40"/>',
      '</g>',
      /* 一层檐（宽，压住墙体） */
      roof(1298, 642, 226, 60, { body: '#242c35', edge: '#3c4752', tile: '#0a0e13', ridgeCol: '#5e6c78', lift: 18 }),
      /* 二层墙 */
      '<path d="M1196 584 L1400 584 L1400 632 L1196 632 Z" fill="#1a222a"/>',
      '<g fill="#ffb45a" opacity=".75">',
        '<rect x="1236" y="596" width="22" height="30"/><rect x="1338" y="596" width="22" height="30"/>',
      '</g>',
      /* 二层檐 */
      roof(1298, 552, 160, 48, { body: '#2a333d', edge: '#46525e', tile: '#0b1016', ridgeCol: '#6a7884', lift: 15 }),
      /* 三层（顶层小楼 + 檐） */
      '<path d="M1246 508 L1350 508 L1350 548 L1246 548 Z" fill="#202832"/>',
      roof(1298, 480, 110, 42, { body: '#303a45', edge: '#4e5c68', tile: '#0c1218', ridgeCol: '#78868f', lift: 13 }),
      /* 顶饰 */
      '<path d="M1298 438 L1298 480" stroke="#5e6c78" stroke-width="4"/>',
      '<circle cx="1298" cy="434" r="7" fill="#8fa0aa"/>',

      /* ---- 两侧角楼 ---- */
      roof(940, 616, 92, 40, { body: '#1f272f', edge: '#303a44', tile: '#090d12', ridgeCol: '#48545f', lift: 12 }),
      roof(1700, 608, 86, 38, { body: '#1f272f', edge: '#303a44', tile: '#090d12', ridgeCol: '#48545f', lift: 12 }),

      /* ---- 旗（城楼两侧，随风向左） ---- */
      '<path d="M1178 438 L1178 330" stroke="#0a0e13" stroke-width="4"/>',
      '<path d="M1178 336 C1140 346 1102 356 1068 366 C1102 378 1140 388 1178 398 Z" fill="#a81f2e"/>',
      '<path d="M1178 336 C1140 346 1102 356 1068 366" stroke="#e8413a" stroke-width="1.8" opacity=".7"/>',
      '<path d="M1428 448 L1428 340" stroke="#0a0e13" stroke-width="4"/>',
      '<path d="M1428 346 C1466 356 1504 366 1538 376 C1504 388 1466 398 1428 408 Z" fill="#a81f2e"/>',

      /* ---- 城墙上火盆 ---- */
      [[1010, 612], [1600, 612]].forEach(function (p) {
        var x = p[0], y = p[1];
        return null;
      }),
      '<path d="M1000 612 L1016 612 L1012 578 L1004 578 Z" fill="#161b21"/>',
      '<ellipse cx="1008" cy="568" rx="20" ry="24" fill="#ff8a3a" opacity=".85"/>',
      '<ellipse cx="1008" cy="572" rx="10" ry="14" fill="#ffe0a8"/>',
      '<ellipse cx="1008" cy="570" rx="52" ry="54" fill="#ff8a3a" opacity=".1"/>',
      '<path d="M1590 612 L1606 612 L1602 578 L1594 578 Z" fill="#161b21"/>',
      '<ellipse cx="1598" cy="568" rx="20" ry="24" fill="#ff8a3a" opacity=".85"/>',
      '<ellipse cx="1598" cy="572" rx="10" ry="14" fill="#ffe0a8"/>',
      '<ellipse cx="1598" cy="570" rx="52" ry="54" fill="#ff8a3a" opacity=".1"/>',

      /* 城墙守军 */
      soldier(1080, 612, 1.0, '#04070a'),
      soldier(1148, 612, .92, '#04070a'),
      soldier(1660, 608, .96, '#04070a'),
      soldier(1728, 608, .88, '#04070a'),

      /* ---- 地面 ---- */
      '<path d="M0 700 L1920 700 L1920 1080 L0 1080 Z" fill="url(#' + u + '-grd)"/>',
      '<path d="M0 700 L1920 700" stroke="#8ab4c8" stroke-width="1.8" opacity=".28"/>',
      groundGrid(700, 1080, 1300, '#3fe4ff', .07),
      groundTexture(700, 1080, '#7a6a50', 80),

      /* 地面士兵（中景） */
      soldier(660, 706, .82, '#04070a', .85),
      soldier(722, 706, .8, '#04070a', .85),
      soldier(1000, 706, .8, '#04070a', .85),
      soldier(1064, 706, .78, '#04070a', .8),

      /* ---- 前景：攻城器械大剪影（压住画面左右下角，不挡主视觉） ---- */
      /* 左下：攻城云梯（斜靠的巨木 + 横档） */
      '<g stroke="#04060a" stroke-width="15" stroke-linecap="round">',
        '<path d="M-30 1080 L268 606"/>',
        '<path d="M86 1080 L322 662"/>',
      '</g>',
      '<g stroke="#04060a" stroke-width="8">',
        '<path d="M14 1014 L118 1022"/><path d="M46 954 L148 962"/><path d="M78 894 L178 902"/>',
        '<path d="M110 834 L208 842"/><path d="M142 774 L238 782"/><path d="M174 714 L268 722"/>',
        '<path d="M206 654 L298 662"/>',
      '</g>',
      /* 左下：破车轮 */
      '<circle cx="70" cy="1018" r="56" stroke="#04060a" stroke-width="12" fill="none"/>',
      '<g stroke="#04060a" stroke-width="6">',
        '<path d="M70 962 L70 1074"/><path d="M14 1018 L126 1018"/>',
        '<path d="M30 978 L110 1058"/><path d="M110 978 L30 1058"/>',
      '</g>',
      /* 左下：大旗（贴边，裁切一部分） */
      '<path d="M196 1080 L206 760" stroke="#04060a" stroke-width="12"/>',
      '<path d="M206 774 C258 792 310 810 352 824 C310 842 258 860 206 878 Z" fill="#8f1a26"/>',
      '<path d="M206 774 C258 792 310 810 352 824" stroke="#e8413a" stroke-width="2.4" opacity=".5"/>',
      '<path d="M212 780 C258 796 304 812 344 824" stroke="#000" stroke-width="2" opacity=".28" fill="none"/>',

      /* 右下：插地的刀枪丛 */
      '<g stroke="#04060a">',
        '<path d="M1584 1080 L1620 812" stroke-width="9"/>',
        '<path d="M1620 818 L1606 776 L1628 790 L1644 768 L1634 824 Z" fill="#04060a" stroke="none"/>',
        '<path d="M1660 1080 L1690 838" stroke-width="8"/>',
        '<path d="M1690 844 L1678 806 L1698 818 L1712 800 L1704 850 Z" fill="#04060a" stroke="none"/>',
        '<path d="M1734 1080 L1760 862" stroke-width="7"/>',
        '<path d="M1760 868 L1750 834 L1768 844 L1780 828 L1774 874 Z" fill="#04060a" stroke="none"/>',
      '</g>',
      /* 右下：破损战车 */
      '<path d="M1790 1080 L1804 950 L1920 950 L1920 1080 Z" fill="#04060a"/>',
      '<circle cx="1832" cy="1006" r="42" stroke="#04060a" stroke-width="10" fill="none"/>',
      '<circle cx="1898" cy="1006" r="42" stroke="#04060a" stroke-width="10" fill="none"/>',

      /* ---- 前景轮廓光：把剪影从暗地面里拉出来 ---- */
      '<g stroke="#ffb06a" fill="none" opacity=".3" stroke-linecap="round">',
        '<path d="M-30 1080 L268 606" stroke-width="2.2"/>',
        '<path d="M86 1080 L322 662" stroke-width="1.8"/>',
        '<path d="M206 774 C258 792 310 810 352 824" stroke-width="2"/>',
        '<path d="M196 1080 L206 760" stroke-width="1.6"/>',
        '<path d="M1584 1080 L1620 812" stroke-width="1.8"/>',
        '<path d="M1660 1080 L1690 838" stroke-width="1.6"/>',
      '</g>',
      '<g stroke="#ffb06a" fill="none" opacity=".22">',
        '<circle cx="70" cy="1018" r="56" stroke-width="2"/>',
        '<circle cx="1832" cy="1006" r="42" stroke-width="1.8"/>',
        '<circle cx="1898" cy="1006" r="42" stroke-width="1.8"/>',
      '</g>',

      /* ---- 地面细节：通往城门的路 + 车辙 + 碎石 ---- */
      '<path d="M1298 828 L1150 1080 L1470 1080 Z" fill="#3a2c1c" opacity=".28"/>',
      '<g stroke="#0a0906" stroke-width="5" opacity=".5" fill="none">',
        '<path d="M1240 840 C1200 920 1180 1000 1170 1080"/>',
        '<path d="M1356 840 C1396 920 1416 1000 1426 1080"/>',
      '</g>',
      '<g fill="#0a0906" opacity=".7">',
        '<ellipse cx="700" cy="880" rx="86" ry="13"/><ellipse cx="1180" cy="946" rx="104" ry="15"/>',
        '<ellipse cx="1520" cy="864" rx="70" ry="11"/><ellipse cx="420" cy="1000" rx="90" ry="12"/>',
      '</g>',
      '<g fill="#5a1418" opacity=".2">',
        '<ellipse cx="760" cy="920" rx="48" ry="8"/><ellipse cx="1300" cy="1000" rx="60" ry="9"/>',
      '</g>',
      /* 城门前的地面火光反射 */
      '<ellipse cx="1298" cy="900" rx="230" ry="60" fill="#ff9a3a" opacity=".07"/>',

      /* ---- 光束 / 雾 / 粒子 ---- */
      '<path d="M1420 452 L1920 900 L1920 1080 L1560 1080 Z" fill="url(#' + u + '-beam)" opacity=".32"/>',
      fogBand(660, 110, '#8ab4c8', .05),
      embers([
        [700, 800, 2.2, .7], [860, 840, 1.5, .5], [1240, 780, 2, .6], [1380, 830, 1.3, .4],
        [560, 920, 1.7, .5], [1620, 900, 1.5, .45], [1020, 960, 2.4, .55], [1800, 820, 1.4, .4],
        [400, 860, 1.3, .35], [1120, 740, 1.7, .5], [640, 1010, 1.6, .4], [1460, 1020, 1.8, .45]
      ], '#ff9a4a'),
      embers([[940, 1000, 1.7, .4], [1520, 960, 1.3, .32], [260, 920, 1.5, .35], [1740, 1040, 1.4, .3]], '#3fe4ff'),
      vignette(u)
    ].join('');
  }

  /* ============================================================
     场景 2 · 血祭祭坛
     ============================================================ */
  function altar(uid) {
    var u = uid;
    var rings = [
      { rx: 470, ry: 66, cy: 902, fill: '#120a1a' },
      { rx: 432, ry: 60, cy: 894, fill: '#1a0f24' },
      { rx: 372, ry: 51, cy: 882, fill: '#221430' },
      { rx: 314, ry: 43, cy: 870, fill: '#2a1a3a' },
      { rx: 258, ry: 35, cy: 858, fill: '#332044' },
      { rx: 208, ry: 28, cy: 848, fill: '#3c274e' }
    ];
    var ringSvg = rings.map(function (r, i) {
      return '<ellipse cx="960" cy="' + r.cy + '" rx="' + r.rx + '" ry="' + r.ry + '" fill="' + r.fill + '"/>' +
        '<ellipse cx="960" cy="' + (r.cy - 4) + '" rx="' + (r.rx * .96) + '" ry="' + (r.ry * .9) + '" fill="#b070d8" opacity="' + (.05 + i * .012) + '"/>' +
        '<path d="M' + (960 - r.rx) + ' ' + r.cy + ' A' + r.rx + ' ' + r.ry + ' 0 0 0 ' + (960 + r.rx) + ' ' + r.cy +
        '" stroke="#000" stroke-width="2.4" opacity=".5" fill="none"/>';
    }).join('');
    var pillarSvg = [[420, 900], [1480, 900]].map(function (p) {
      var x = p[0], y = p[1];
      var hw = 34;
      return '<path d="M' + (x - hw) + ' ' + y + ' L' + (x - hw + 6) + ' 500 L' + (x + hw - 6) + ' 500 L' + (x + hw) + ' ' + y + ' Z" fill="url(#' + u + '-pillar)"/>' +
        /* 柱身竖向凹槽 */
        '<g stroke="#0a0512" stroke-width="2" opacity=".55">' +
          '<path d="M' + (x - 16) + ' 528 L' + (x - 20) + ' ' + (y - 16) + '"/>' +
          '<path d="M' + (x + 2) + ' 528 L' + (x + 2) + ' ' + (y - 16) + '"/>' +
          '<path d="M' + (x + 18) + ' 528 L' + (x + 22) + ' ' + (y - 16) + '"/>' +
        '</g>' +
        /* 柱础（两层） */
        '<path d="M' + (x - 46) + ' ' + y + ' L' + (x - 40) + ' 858 L' + (x + 40) + ' 858 L' + (x + 46) + ' ' + y + ' Z" fill="#2a1a3a"/>' +
        '<path d="M' + (x - 40) + ' 858 L' + (x + 40) + ' 858 L' + (x + 38) + ' 846 L' + (x - 38) + ' 846 Z" fill="#3a2450"/>' +
        '<path d="M' + (x - 46) + ' ' + y + ' L' + (x - 40) + ' 858" stroke="#b070d8" stroke-width="1.6" opacity=".3"/>' +
        /* 柱头（斗拱意象） */
        '<path d="M' + (x - 42) + ' 500 L' + (x + 42) + ' 500 L' + (x + 34) + ' 528 L' + (x - 34) + ' 528 Z" fill="#3a2450"/>' +
        '<path d="M' + (x - 42) + ' 500 L' + (x + 42) + ' 500" stroke="#e0a8ff" stroke-width="2" opacity=".45"/>' +
        /* 柱身受光边 */
        '<path d="M' + (x - hw + 6) + ' 500 L' + (x - hw) + ' ' + y + '" stroke="#c070e8" stroke-width="2" opacity=".34"/>' +
        flameStack(x, 500, 76, 140, '#8a2ab8', '#c060e8', '#f0c0ff');
    }).join('');
    var out = [
      '<defs>',
      '<linearGradient id="' + u + '-sky" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#06040c"/><stop offset=".34" stop-color="#160d20"/>',
        '<stop offset=".62" stop-color="#331a3e"/><stop offset=".84" stop-color="#4a2452"/><stop offset="1" stop-color="#0a0610"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-glow" cx=".5" cy=".5" r=".5">',
        '<stop offset="0" stop-color="#e0a0ff" stop-opacity=".5"/>',
        '<stop offset=".34" stop-color="#a050c8" stop-opacity=".2"/>',
        '<stop offset="1" stop-color="#601080" stop-opacity="0"/>',
      '</radialGradient>',
      '<linearGradient id="' + u + '-grd" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#33204a"/><stop offset=".3" stop-color="#1e1230"/><stop offset="1" stop-color="#0a0512"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-pillar" x1="0" y1="0" x2="1" y2="0">',
        '<stop offset="0" stop-color="#3a2450"/><stop offset=".3" stop-color="#241634"/><stop offset="1" stop-color="#0e0816"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-vig" cx=".5" cy=".46" r=".66">',
        '<stop offset=".34" stop-color="#000" stop-opacity="0"/>',
        '<stop offset="1" stop-color="#000" stop-opacity=".88"/>',
      '</radialGradient>',
      '<filter id="__smoke__" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="24"/></filter>',
      '</defs>',

      '<rect width="1920" height="1080" fill="url(#' + u + '-sky)"/>',
      '<circle cx="960" cy="500" r="540" fill="url(#' + u + '-glow)"/>',
      '<circle cx="960" cy="500" r="300" fill="url(#' + u + '-glow)" opacity=".65"/>',

      /* ---- 远景山脊 ---- */
      ridge([[0, 640], [190, 546], [340, 604], [500, 530], [680, 618], [860, 560], [1040, 632],
        [1220, 556], [1400, 620], [1580, 548], [1760, 618], [1920, 570]], 720, '#150c1e', .92),
      ridgeEdge([[0, 640], [190, 546], [340, 604], [500, 530], [680, 618], [860, 560], [1040, 632],
        [1220, 556], [1400, 620], [1580, 548], [1760, 618], [1920, 570]], '#8a5ab0', 1.4, .22),

      /* ---- 台基 ---- */
      ringSvg,
      /* 台缘发光 */
      '<g stroke="#c070e8" fill="none" opacity=".42">',
        '<ellipse cx="960" cy="894" rx="432" ry="60"/>',
        '<ellipse cx="960" cy="870" rx="314" ry="43"/>',
        '<ellipse cx="960" cy="848" rx="208" ry="28"/>',
      '</g>',

      /* ---- 中央祭台：三级台阶 + 方台 ---- */
      /* 台阶 */
      '<path d="M792 848 L1128 848 L1108 820 L812 820 Z" fill="#2a1838"/>',
      '<path d="M812 820 L1108 820 L1092 794 L828 794 Z" fill="#321e42"/>',
      '<path d="M828 794 L1092 794 L1080 770 L840 770 Z" fill="#3a2450"/>',
      '<g stroke="#c070e8" stroke-width="1.4" opacity=".4" fill="none">',
        '<path d="M792 848 L1128 848"/><path d="M812 820 L1108 820"/><path d="M828 794 L1092 794"/>',
      '</g>',
      /* 台身 */
      '<path d="M852 770 L1068 770 L1068 690 L852 690 Z" fill="#2c1a3c"/>',
      '<path d="M852 690 L1068 690 L1052 676 L868 676 Z" fill="#3e2656"/>',
      /* 台身受光面（左） */
      '<path d="M852 690 L876 690 L876 770 L852 770 Z" fill="#d0a0f0" opacity=".13"/>',
      /* 台身顶部亮边 */
      '<path d="M852 690 L1068 690" stroke="#f0c0ff" stroke-width="2" opacity=".55"/>',
      /* 台身符文 */
      '<g stroke="#f0c0ff" fill="none" opacity=".55">',
        '<path d="M884 712 L1036 712"/><path d="M884 728 L1036 728"/>',
        '<circle cx="960" cy="748" r="15"/><circle cx="960" cy="748" r="6"/>',
        '<path d="M960 730 L960 766"/><path d="M942 748 L978 748"/>',
      '</g>',
      /* 台上：三个悬浮的紫焰（一主两辅，不要糊成一片） */
      flameStack(960, 686, 96, 132, '#8a2ab8', '#c060e8', '#f4d0ff'),
      flameStack(898, 688, 46, 66, '#7a22a8', '#b050d8', '#e8c0ff'),
      flameStack(1022, 688, 46, 66, '#7a22a8', '#b050d8', '#e8c0ff'),

      /* ---- 石柱 ---- */
      pillarSvg,

      /* ---- 悬浮符文环 ---- */
      '<g stroke="#c070e8" fill="none" opacity=".3">',
        '<ellipse cx="960" cy="600" rx="300" ry="96"/>',
        '<ellipse cx="960" cy="600" rx="232" ry="74"/>',
        '<ellipse cx="960" cy="600" rx="164" ry="52"/>',
      '</g>',
      '<g stroke="#e0a8ff" fill="none" opacity=".2">',
        '<ellipse cx="960" cy="600" rx="266" ry="85" stroke-dasharray="7 16"/>',
        '<ellipse cx="960" cy="600" rx="198" ry="63" stroke-dasharray="5 12"/>',
      '</g>',

      /* ---- 悬浮粒子 ---- */
      embers([
        [720, 340, 2.6, .7], [1200, 310, 2.4, .6], [1300, 566, 2.2, .55], [640, 596, 2.4, .6],
        [1080, 260, 2, .5], [830, 280, 1.8, .45], [1390, 436, 2.2, .5], [540, 466, 1.8, .4],
        [960, 386, 2, .45], [760, 626, 1.6, .4]
      ], '#e0a8ff'),
      embers([[790, 466, 1.4, .45], [1150, 446, 1.2, .35], [900, 296, 1.6, .4], [1320, 666, 1.2, .3]], '#ffd0ff'),

      /* ---- 地面 ---- */
      '<path d="M0 900 L1920 900 L1920 1080 L0 1080 Z" fill="url(#' + u + '-grd)"/>',
      '<path d="M0 900 L1920 900" stroke="#a050c8" stroke-width="1.4" opacity=".22"/>',
      groundGrid(900, 1080, 960, '#c070e8', .06),
      groundTexture(900, 1080, '#5a2a70', 50),

      /* 地面血纹 */
      '<g stroke="#8a2aa0" fill="none" opacity=".26">',
        '<path d="M280 992 C420 964 520 1002 640 982 S860 954 980 992"/>',
        '<path d="M960 1030 C1080 1002 1200 1040 1320 1012 S1520 982 1640 1020"/>',
      '</g>',
      /* 中央地面光池 */
      '<ellipse cx="960" cy="880" rx="240" ry="46" fill="#c070e8" opacity=".1"/>',
      embers([
        [420, 720, 2.2, .6], [1480, 700, 2, .5], [700, 880, 1.8, .45], [1250, 860, 2, .5],
        [900, 660, 1.6, .4], [1120, 740, 1.4, .35], [560, 950, 1.8, .4], [1600, 920, 1.6, .35]
      ], '#e0a8ff'),
      vignette(u)
    ];
    return out.join('');
  }

  /* ============================================================
     场景 3 · 官渡营寨（夜袭）
     ============================================================ */
  function guandu(uid) {
    var u = uid;

    /* 一座营帐：脊线 + 两坡 + 门帘 + 灯火 */
    function tent(cx, baseY, halfW, h, lit, dim) {
      var out = [];
      var topY = baseY - h;
      var k = dim == null ? 1 : dim;
      /* 帐身（梯形） */
      out.push('<path d="M' + n(cx - halfW) + ' ' + baseY + ' L' + n(cx - halfW * .52) + ' ' + topY +
        ' L' + n(cx + halfW * .52) + ' ' + topY + ' L' + n(cx + halfW) + ' ' + baseY + ' Z" fill="#132a36"/>');
      /* 受光面（左上） */
      out.push('<path d="M' + n(cx - halfW) + ' ' + baseY + ' L' + n(cx - halfW * .52) + ' ' + topY +
        ' L' + n(cx - halfW * .06) + ' ' + topY + ' L' + n(cx - halfW * .10) + ' ' + baseY + ' Z" fill="#2e5868" opacity="' + (.55 * k) + '"/>');
      /* 右坡暗面 */
      out.push('<path d="M' + n(cx + halfW * .52) + ' ' + topY + ' L' + n(cx + halfW) + ' ' + baseY +
        ' L' + n(cx + halfW * .30) + ' ' + baseY + ' L' + n(cx + halfW * .16) + ' ' + topY + ' Z" fill="#04090d" opacity=".55"/>');
      /* 帐布褶 */
      out.push('<g stroke="#08161e" stroke-width="1.8" opacity=".6">',
        '<path d="M' + n(cx - halfW * .46) + ' ' + n(topY + 12) + ' L' + n(cx - halfW * .62) + ' ' + baseY + '"/>',
        '<path d="M' + n(cx - halfW * .20) + ' ' + n(topY + 12) + ' L' + n(cx - halfW * .26) + ' ' + baseY + '"/>',
        '<path d="M' + n(cx + halfW * .24) + ' ' + n(topY + 12) + ' L' + n(cx + halfW * .36) + ' ' + baseY + '"/>',
        '</g>');
      /* 门帘（开口，透出内部暖光） */
      out.push('<path d="M' + n(cx - halfW * .17) + ' ' + baseY + ' L' + n(cx - halfW * .11) + ' ' + n(topY + 26) +
        ' L' + n(cx + halfW * .11) + ' ' + n(topY + 26) + ' L' + n(cx + halfW * .17) + ' ' + baseY + ' Z" fill="#050c11"/>');
      if (lit) {
        /* 门内的灯火（小、集中，不要散成光球） */
        out.push('<path d="M' + n(cx - halfW * .10) + ' ' + baseY + ' L' + n(cx - halfW * .07) + ' ' + n(topY + 34) +
          ' L' + n(cx + halfW * .07) + ' ' + n(topY + 34) + ' L' + n(cx + halfW * .10) + ' ' + baseY + ' Z" fill="#ffb45a" opacity="' + (.92 * k) + '"/>');
        out.push('<path d="M' + n(cx - halfW * .06) + ' ' + baseY + ' L' + n(cx - halfW * .04) + ' ' + n(topY + 42) +
          ' L' + n(cx + halfW * .04) + ' ' + n(topY + 42) + ' L' + n(cx + halfW * .06) + ' ' + baseY + ' Z" fill="#ffe8c0" opacity="' + (.8 * k) + '"/>');
        /* 门口地面的一小片光 */
        out.push('<ellipse cx="' + n(cx) + '" cy="' + n(baseY + 6) + '" rx="' + n(halfW * .34) + '" ry="' + n(halfW * .10) + '" fill="#ffb45a" opacity="' + (.2 * k) + '"/>');
      }
      /* 帐顶脊 + 旗 */
      out.push('<path d="M' + n(cx - halfW * .56) + ' ' + n(topY) + ' L' + n(cx + halfW * .56) + ' ' + n(topY) +
        '" stroke="#0c1e26" stroke-width="4"/>');
      out.push('<path d="M' + n(cx) + ' ' + n(topY) + ' L' + n(cx) + ' ' + n(topY - 20) + '" stroke="#0c1e26" stroke-width="2.2"/>');
      out.push('<path d="M' + n(cx) + ' ' + n(topY - 20) + ' L' + n(cx + 15) + ' ' + n(topY - 14) + ' L' + n(cx) + ' ' + n(topY - 8) + ' Z" fill="#a81f2e" opacity="' + (.7 * k) + '"/>');
      return out.join('');
    }

    var out = [
      '<defs>',
      '<linearGradient id="' + u + '-sky" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#030a11"/><stop offset=".3" stop-color="#081c2a"/>',
        '<stop offset=".6" stop-color="#123646"/><stop offset=".82" stop-color="#1c4c5c"/><stop offset="1" stop-color="#050c12"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-moon" cx=".5" cy=".5" r=".5">',
        '<stop offset="0" stop-color="#e0f4ff" stop-opacity=".9"/>',
        '<stop offset=".22" stop-color="#9ce0f4" stop-opacity=".3"/>',
        '<stop offset="1" stop-color="#3fa8c8" stop-opacity="0"/>',
      '</radialGradient>',
      '<linearGradient id="' + u + '-mtn" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#0c202c"/><stop offset="1" stop-color="#050d14"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-grd" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#0b1a24"/><stop offset="1" stop-color="#03070c"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-vig" cx=".5" cy=".46" r=".66">',
        '<stop offset=".36" stop-color="#000" stop-opacity="0"/>',
        '<stop offset="1" stop-color="#000" stop-opacity=".88"/>',
      '</radialGradient>',
      '<filter id="__smoke__" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="24"/></filter>',
      '</defs>',

      '<rect width="1920" height="1080" fill="url(#' + u + '-sky)"/>',
      /* 月亮 */
      '<circle cx="1440" cy="226" r="230" fill="url(#' + u + '-moon)"/>',
      '<circle cx="1440" cy="226" r="58" fill="#eafaff" opacity=".8"/>',
      '<circle cx="1422" cy="212" r="13" fill="#c4e4f0" opacity=".4"/>',
      '<circle cx="1456" cy="242" r="8" fill="#c4e4f0" opacity=".35"/>',
      '<circle cx="1436" cy="250" r="5" fill="#c4e4f0" opacity=".3"/>',
      /* 星 */
      '<g fill="#e0f4ff" opacity=".65">',
        '<circle cx="220" cy="112" r="1.6"/><circle cx="408" cy="190" r="1.2"/>',
        '<circle cx="612" cy="94" r="1.4"/><circle cx="848" cy="172" r="1.1"/>',
        '<circle cx="1064" cy="84" r="1.5"/><circle cx="1690" cy="142" r="1.3"/>',
        '<circle cx="1826" cy="272" r="1.1"/><circle cx="296" cy="312" r="1"/>',
      '</g>',
      /* 薄云 */
      '<g opacity=".1">',
        '<ellipse cx="700" cy="290" rx="470" ry="8" fill="#b8dcec"/>',
        '<ellipse cx="1520" cy="392" rx="500" ry="9" fill="#b8dcec"/>',
      '</g>',

      /* ---- 远山 ---- */
      ridge([[0, 656], [200, 542], [372, 618], [548, 524], [742, 648], [930, 570], [1120, 650],
        [1300, 560], [1500, 646], [1690, 552], [1920, 656]], 720, 'url(#' + u + '-mtn)', .95),
      ridgeEdge([[0, 656], [200, 542], [372, 618], [548, 524], [742, 648], [930, 570], [1120, 650],
        [1300, 560], [1500, 646], [1690, 552], [1920, 656]], '#6fb8d8', 1.5, .3),
      ridge([[0, 706], [240, 660], [470, 700], [700, 656], [940, 706], [1180, 664],
        [1420, 706], [1660, 660], [1920, 700]], 760, '#040a10', .9),

      /* ---- 中景营帐：分三层纵深，不是一条平线 ---- */
      /* 远排（小、暗） */
      tent(300, 726, 58, 64, false, .45),
      tent(620, 726, 54, 60, true, .4),
      tent(1000, 726, 58, 64, false, .45),
      tent(1300, 726, 54, 60, true, .4),
      tent(1580, 726, 56, 62, false, .45),
      /* 中排 */
      tent(470, 772, 92, 112, true, .85),
      tent(760, 772, 84, 100, true, .8),
      tent(1120, 772, 92, 110, true, .85),
      tent(1420, 772, 80, 96, false, .7),
      tent(1680, 772, 72, 86, true, .6),
      /* 近排（大，压住地面） */
      tent(200, 848, 132, 168, true, 1),
      tent(560, 848, 118, 148, false, .9),
      tent(1760, 848, 120, 152, true, .85),

      /* ---- 望楼 ---- */
      '<path d="M690 640 L700 400 L716 400 L726 640 Z" fill="#08141c"/>',
      '<path d="M694 640 L702 400 L706 400 L712 640 Z" fill="#12242e" opacity=".6"/>',
      /* 楼台 */
      '<path d="M662 400 L754 400 L744 376 L672 376 Z" fill="#16262f"/>',
      '<path d="M672 376 L744 376 L738 362 L678 362 Z" fill="#1e3038"/>',
      '<path d="M662 400 L754 400" stroke="#4a7a90" stroke-width="1.6" opacity=".45"/>',
      /* 栏 */
      '<g stroke="#0a1820" stroke-width="2">',
        '<path d="M666 388 L750 388"/><path d="M670 378 L746 378"/>',
      '</g>',
      /* 旗 */
      '<path d="M708 362 L708 322" stroke="#0a1820" stroke-width="3"/>',
      '<path d="M708 326 L740 336 L708 348 Z" fill="#a81f2e"/>',

      /* ---- 栅栏 ---- */
      '<g stroke="#08141c" stroke-width="9" opacity=".95">',
        '<path d="M0 764 L0 646"/><path d="M58 764 L58 646"/><path d="M116 764 L116 646"/>',
        '<path d="M174 764 L174 646"/><path d="M232 764 L232 646"/><path d="M290 764 L290 646"/>',
        '<path d="M1630 764 L1630 646"/><path d="M1688 764 L1688 646"/><path d="M1746 764 L1746 646"/>',
        '<path d="M1804 764 L1804 646"/><path d="M1862 764 L1862 646"/><path d="M1920 764 L1920 646"/>',
      '</g>',
      '<g stroke="#142430" stroke-width="7">',
        '<path d="M-10 692 L312 682"/><path d="M-10 734 L312 724"/>',
        '<path d="M1612 692 L1930 682"/><path d="M1612 734 L1930 724"/>',
      '</g>',

      /* ---- 地面 ---- */
      '<path d="M0 764 L1920 764 L1920 1080 L0 1080 Z" fill="url(#' + u + '-grd)"/>',
      '<path d="M0 764 L1920 764" stroke="#3fa8c8" stroke-width="1.5" opacity=".26"/>',
      groundGrid(764, 1080, 960, '#3fe4ff', .085),
      groundTexture(764, 1080, '#2a4a5c', 60),
      /* 月光在地面的光带 */
      '<path d="M1260 764 L1920 1080 L980 1080 L1140 764 Z" fill="#8dd8f0" opacity=".045"/>',

      /* ---- 地面士兵 ---- */
      soldier(348, 766, .95, '#04080c'),
      soldier(1086, 766, .9, '#04080c'),
      soldier(1532, 766, .95, '#04080c'),

      /* ---- 前景：贴边的营帐与旗杆，把画面下缘压住 ---- */
      /* 左下大帐（只露一角） */
      '<path d="M-40 1080 L60 880 L300 880 L400 1080 Z" fill="#040a0e"/>',
      '<path d="M60 880 L300 880" stroke="#0d1e28" stroke-width="6"/>',
      '<path d="M170 880 L170 828" stroke="#040a0e" stroke-width="5"/>',
      '<path d="M170 830 L204 844 L170 858 Z" fill="#8f1a26" opacity=".8"/>',
      '<path d="M-40 1080 L60 880" stroke="#4a8ea8" stroke-width="2" opacity=".16" fill="none"/>',
      /* 右下大帐（只露一角） */
      '<path d="M1540 1080 L1640 890 L1900 890 L1990 1080 Z" fill="#040a0e"/>',
      '<path d="M1640 890 L1900 890" stroke="#0d1e28" stroke-width="6"/>',
      '<path d="M1770 890 L1770 838" stroke="#040a0e" stroke-width="5"/>',
      '<path d="M1770 840 L1804 854 L1770 868 Z" fill="#8f1a26" opacity=".8"/>',
      '<path d="M1990 1080 L1900 890" stroke="#4a8ea8" stroke-width="2" opacity=".14" fill="none"/>',
      /* 前景火把（挂在帐边） */
      '<path d="M470 1080 L486 962 L502 962 L518 1080 Z" fill="#050a0e"/>',
      '<path d="M494 966 L494 938" stroke="#3a2a18" stroke-width="7"/>',
      flameStack(494, 938, 44, 74, '#ff6a22', '#ffb45a', '#ffe8c0'),
      '<ellipse cx="494" cy="948" rx="54" ry="58" fill="#ff8a3a" opacity=".07"/>',
      '<path d="M1430 1080 L1414 962 L1398 962 L1382 1080 Z" fill="#050a0e"/>',
      '<path d="M1406 966 L1406 938" stroke="#3a2a18" stroke-width="7"/>',
      flameStack(1406, 938, 44, 74, '#ff6a22', '#ffb45a', '#ffe8c0'),
      '<ellipse cx="1406" cy="948" rx="54" ry="58" fill="#ff8a3a" opacity=".07"/>',
      /* 前景地面：踩踏出的土路 + 车辙 */
      '<path d="M700 800 C660 900 640 990 620 1080 L1420 1080 C1390 990 1360 900 1330 800 Z" fill="#22404e" opacity=".18"/>',
      '<g stroke="#0a1a24" stroke-width="5" opacity=".4" fill="none">',
        '<path d="M760 812 C720 906 700 994 686 1080"/>',
        '<path d="M1280 812 C1320 906 1340 994 1354 1080"/>',
      '</g>',

      /* ---- 碎石 ---- */
      '<g fill="#050c12" opacity=".8">',
        '<ellipse cx="600" cy="884" rx="56" ry="10"/><ellipse cx="1100" cy="944" rx="72" ry="12"/>',
        '<ellipse cx="1560" cy="864" rx="50" ry="9"/><ellipse cx="300" cy="1004" rx="66" ry="11"/>',
      '</g>',

      embers([
        [300, 784, 1.6, .5], [900, 824, 1.4, .4], [1300, 804, 1.6, .45],
        [1600, 904, 1.3, .35], [700, 964, 1.8, .45], [1200, 1004, 1.5, .4]
      ], '#ff9a4a'),
      embers([[500, 704, 1.4, .45], [1450, 684, 1.2, .35], [1000, 764, 1.6, .4]], '#8df2ff'),
      fogBand(700, 140, '#8dd8f0', .05),
      vignette(u)
    ];
    return out.join('');
  }

  /* ============================================================
     场景 4 · 洛阳焚城
     ============================================================ */
  function luoyang(uid) {
    var u = uid;

    /* 一座燃烧的楼阁：多层飞檐 + 窗 + 火焰 */
    function pavilion(cx, baseY, halfW, floors, fire) {
      var out = [];
      var y = baseY;
      for (var f = 0; f < floors; f++) {
        var w = halfW * (1 - f * 0.14);
        var h = 62 - f * 4;
        /* 墙体 */
        out.push('<path d="M' + n(cx - w) + ' ' + n(y) + ' L' + n(cx - w) + ' ' + n(y - h) +
          ' L' + n(cx + w) + ' ' + n(y - h) + ' L' + n(cx + w) + ' ' + n(y) + ' Z" fill="#1c0a06"/>');
        /* 左侧受火光面 */
        out.push('<path d="M' + n(cx - w) + ' ' + n(y) + ' L' + n(cx - w) + ' ' + n(y - h) +
          ' L' + n(cx - w * .55) + ' ' + n(y - h) + ' L' + n(cx - w * .55) + ' ' + n(y) + ' Z" fill="#ff7a2a" opacity=".14"/>');
        /* 窗 */
        var nWin = Math.max(2, Math.round(w / 30));
        for (var i = 0; i < nWin; i++) {
          var wx = cx - w * .74 + (w * 1.48) * (i / Math.max(1, nWin - 1));
          out.push('<rect x="' + n(wx - 9) + '" y="' + n(y - h + 14) + '" width="18" height="30" fill="#ffb45a" opacity=".85"/>');
          out.push('<rect x="' + n(wx - 9) + '" y="' + n(y - h + 14) + '" width="18" height="9" fill="#ffe8c0" opacity=".6"/>');
        }
        /* 檐 */
        out.push(roof(cx, y - h - 34, w + 34, 34, {
          body: '#2a0e08', edge: '#3c160c', tile: '#160705', ridgeCol: '#4a1c10', lift: 11
        }));
        y = y - h - 34;
      }
      /* 火焰：从每层檐口窜出 */
      if (fire) {
        out.push(flameStack(cx - halfW * .52, y + 40, halfW * .6, 150, '#ff5a1a', '#ff9a3a', '#ffd9a0'));
        out.push(flameStack(cx + halfW * .46, y + 44, halfW * .52, 130, '#ff5a1a', '#ff9a3a', '#ffd9a0'));
        out.push(flameStack(cx, y + 10, halfW * .78, 210, '#ff6a22', '#ffb45a', '#ffe8c0'));
      }
      return out.join('');
    }

    var out = [
      '<defs>',
      '<linearGradient id="' + u + '-sky" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#160604"/><stop offset=".24" stop-color="#3e1408"/>',
        '<stop offset=".50" stop-color="#8a3812"/><stop offset=".70" stop-color="#c06820"/>',
        '<stop offset=".86" stop-color="#7a2c0c"/><stop offset="1" stop-color="#1a0704"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-fire" cx=".5" cy=".5" r=".5">',
        '<stop offset="0" stop-color="#ffd08a" stop-opacity=".85"/>',
        '<stop offset=".3" stop-color="#ff8a3a" stop-opacity=".42"/>',
        '<stop offset="1" stop-color="#c03010" stop-opacity="0"/>',
      '</radialGradient>',
      '<linearGradient id="' + u + '-grd" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#2e1208"/><stop offset=".4" stop-color="#180804"/><stop offset="1" stop-color="#080302"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-vig" cx=".5" cy=".5" r=".66">',
        '<stop offset=".34" stop-color="#000" stop-opacity="0"/>',
        '<stop offset="1" stop-color="#000" stop-opacity=".85"/>',
      '</radialGradient>',
      smokeDefs(u, '#1a0806'),
      smokeDefs(u + '2', '#3a1a0c'),
      '</defs>',

      '<rect width="1920" height="1080" fill="url(#' + u + '-sky)"/>',
      '<circle cx="960" cy="620" r="640" fill="url(#' + u + '-fire)"/>',

      /* 烟柱 */
      smoke(300, 690, 340, 520, u + '-smoke', .85),
      smoke(940, 690, 420, 640, u + '-smoke', .9),
      smoke(1560, 690, 330, 540, u + '-smoke', .85),
      smoke(640, 650, 240, 400, u + '-smoke2', .6),
      smoke(1240, 650, 260, 420, u + '-smoke2', .6),

      /* 远处城墙剪影 */
      '<path d="M0 690 L1920 690 L1920 726 L0 726 Z" fill="#160705" opacity=".92"/>',
      merlons(80, 1900, 690, 22, 44, 28, '#1c0906'),

      /* ---- 主楼 ---- */
      pavilion(880, 700, 140, 2, true),
      /* ---- 侧楼 ---- */
      pavilion(1480, 700, 88, 2, true),
      pavilion(300, 700, 70, 1, true),

      /* ---- 地面 ---- */
      '<path d="M0 700 L1920 700 L1920 1080 L0 1080 Z" fill="url(#' + u + '-grd)"/>',
      '<path d="M0 700 L1920 700" stroke="#ff8a3a" stroke-width="1.8" opacity=".3"/>',
      groundGrid(700, 1080, 960, '#ffb45a', .07),
      groundTexture(700, 1080, '#8a3a12', 70),
      /* 地面火光反射 */
      '<ellipse cx="880" cy="860" rx="420" ry="90" fill="#ff8a3a" opacity=".08"/>',
      '<ellipse cx="1480" cy="880" rx="260" ry="60" fill="#ff8a3a" opacity=".06"/>',

      /* ---- 地面火焰 ---- */
      flameStack(230, 812, 108, 168, '#ff5a1a', '#ff9a3a', '#ffd9a0'),
      flameStack(1680, 832, 108, 168, '#ff5a1a', '#ff9a3a', '#ffd9a0'),
      flameStack(520, 892, 76, 120, '#ff6a22', '#ffb45a', '#ffe8c0'),
      flameStack(1430, 908, 76, 120, '#ff6a22', '#ffb45a', '#ffe8c0'),
      flameStack(120, 950, 66, 100, '#ff5a1a', '#ff9a3a', '#ffd9a0'),
      flameStack(1830, 968, 66, 100, '#ff5a1a', '#ff9a3a', '#ffd9a0'),
      /* 地面火光在焦土上的反照 */
      '<ellipse cx="230" cy="860" rx="150" ry="34" fill="#ff8a3a" opacity=".1"/>',
      '<ellipse cx="1680" cy="880" rx="150" ry="34" fill="#ff8a3a" opacity=".1"/>',

      /* ---- 前景：倒塌的梁柱与残墙（压住画面下缘，制造纵深） ---- */
      /* 左下：烧塌的巨梁（粗，斜插，占满左下角） */
      '<path d="M-60 1080 L420 760 L470 830 L-20 1080 Z" fill="#050201"/>',
      '<path d="M-60 1080 L420 760" stroke="#ff8a3a" stroke-width="3" opacity=".3"/>',
      '<path d="M60 1080 L330 916 L352 954 L90 1080 Z" fill="#050201"/>',
      /* 左下：残墙 + 断裂的斗拱 */
      '<path d="M-20 1080 L-20 884 L170 884 L170 928 L246 928 L246 1080 Z" fill="#080302"/>',
      '<path d="M-20 884 L170 884" stroke="#ff9a3a" stroke-width="2.6" opacity=".28"/>',
      '<path d="M170 928 L246 928" stroke="#ff9a3a" stroke-width="2.2" opacity=".22"/>',
      '<path d="M170 884 L170 928" stroke="#ff9a3a" stroke-width="1.8" opacity=".18"/>',
      /* 右下：倒塌的檐角（大块剪影） */
      '<path d="M1470 1080 L1540 906 L1920 906 L1920 1080 Z" fill="#060201"/>',
      '<path d="M1500 906 L1960 852 L1920 906 L1540 906 Z" fill="#060201"/>',
      '<path d="M1500 906 L1960 852" stroke="#ff9a3a" stroke-width="3" opacity=".32"/>',
      '<path d="M1540 906 L1920 906" stroke="#ff8a3a" stroke-width="2" opacity=".2"/>',
      /* 右下：焦黑的柱子 */
      '<path d="M1690 1080 L1706 884 L1742 884 L1758 1080 Z" fill="#040101"/>',
      '<path d="M1706 884 L1742 884" stroke="#ff8a3a" stroke-width="2.2" opacity=".24"/>',

      /* ---- 焦土 ---- */
      '<g fill="#180804" opacity=".85">',
        '<ellipse cx="600" cy="884" rx="60" ry="11"/><ellipse cx="1200" cy="944" rx="74" ry="13"/>',
        '<ellipse cx="1600" cy="864" rx="52" ry="10"/>',
      '</g>',

      /* ---- 飘散火星 ---- */
      embers([
        [320, 620, 2.4, .8], [480, 540, 2, .65], [700, 460, 2.6, .75], [860, 400, 2, .6],
        [1020, 480, 2.4, .75], [1180, 380, 1.8, .55], [1340, 520, 2.2, .7], [1500, 440, 2, .65],
        [1640, 560, 2.4, .75], [1800, 480, 1.8, .55], [400, 760, 1.8, .5], [900, 820, 2, .55],
        [1300, 780, 1.8, .5], [1700, 860, 2, .55], [560, 900, 1.6, .45], [1120, 1000, 1.8, .45]
      ], '#ffb45a'),
      embers([
        [380, 660, 1.4, .45], [780, 500, 1.2, .35], [1260, 600, 1.4, .4],
        [1560, 700, 1.2, .35], [980, 900, 1.4, .4]
      ], '#ffe3a0'),
      fogBand(620, 200, '#ff8a3a', .05),
      vignette(u)
    ];
    return out.join('');
  }

  var SCENES = { hulao: hulao, altar: altar, guandu: guandu, luoyang: luoyang };

  global.SceneKit = {
    render: function (s) {
      var uid = 'sc' + (++_uid);
      var fn = SCENES[s.id];
      return svg(fn ? fn(uid) : '');
    }
  };
})(window);
