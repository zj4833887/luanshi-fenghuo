/* ============================================================
   乱世烽火 · HERO KIT  v5
   截面驱动的武将立绘生成器

   为什么是这种结构
   ---------------
   v1–v3 把人当成矩形拼贴，所以永远是「纸片玩偶」。
   v5 先定义躯干的一串横截面（y + 半宽），所有甲片都从截面派生：
   胸甲 / 腹甲 / 甲裙 / 腰带 = 同一条截面的不同切片。
   这样甲片永远贴合身体，不会出现缝隙漏腿、甲片错位。

   头身比 7.5，肩宽 2.6 头，重心压在右腿。

   viewBox 560 × 940  ·  头顶 y=96  ·  脚底 y=890
   ============================================================ */
(function (global) {
  'use strict';

  var VB = { w: 560, h: 940 };
  var _uid = 0;
  var CX = 280;

  var A = {
    cx: CX,
    headTop: 96, chinY: 202, headH: 106,
    neckTop: 196, neckBot: 248,
    shoulderY: 246, chestY: 320, waistY: 428, hipY: 490,
    crotchY: 524, kneeY: 690, ankleY: 862, groundY: 890,
    shX: 96, shY: 258,
    elbowY: 436, wristY: 566, handBotY: 606
  };

  /* 躯干截面 */
  var BODY = [
    { y: 238, w: 96 }, { y: 262, w: 100 }, { y: 300, w: 98 },
    { y: 346, w: 90 }, { y: 392, w: 80 }, { y: 428, w: 72 },
    { y: 460, w: 80 }, { y: 492, w: 86 }, { y: 518, w: 82 }
  ];

  function n(v) { return Math.round(v * 10) / 10; }

  function widthAt(y) {
    var s = BODY;
    if (y <= s[0].y) return s[0].w;
    if (y >= s[s.length - 1].y) return s[s.length - 1].w;
    for (var i = 0; i < s.length - 1; i++) {
      if (y >= s[i].y && y <= s[i + 1].y) {
        var t = (y - s[i].y) / (s[i + 1].y - s[i].y);
        return s[i].w + (s[i + 1].w - s[i].w) * t;
      }
    }
    return s[0].w;
  }

  function smooth(pts, close) {
    if (pts.length < 2) return '';
    var d = 'M' + n(pts[0][0]) + ' ' + n(pts[0][1]);
    for (var i = 0; i < pts.length - 1; i++) {
      var p0 = pts[i - 1] || pts[i];
      var p1 = pts[i], p2 = pts[i + 1];
      var p3 = pts[i + 2] || p2;
      d += ' C' + n(p1[0] + (p2[0] - p0[0]) / 6) + ' ' + n(p1[1] + (p2[1] - p0[1]) / 6) +
        ' ' + n(p2[0] - (p3[0] - p1[0]) / 6) + ' ' + n(p2[1] - (p3[1] - p1[1]) / 6) +
        ' ' + n(p2[0]) + ' ' + n(p2[1]);
    }
    return d + (close ? ' Z' : '');
  }

  /* 躯干截面切片 */
  function slice(y0, y1, inset, grow) {
    inset = inset || 0;
    grow = grow || 0;
    var ys = [y0];
    BODY.forEach(function (s) { if (s.y > y0 && s.y < y1) ys.push(s.y); });
    ys.push(y1);
    var L = [], R = [];
    ys.forEach(function (y) {
      var w = widthAt(y) - inset + grow;
      L.push([CX - w, y]);
      R.push([CX + w, y]);
    });
    return smooth(R.concat(L.slice().reverse()), true);
  }

  /* 锥形肢体 */
  function limb(x0, y0, x1, y1, w0, w1, bow) {
    bow = bow || 0;
    var dx = x1 - x0, dy = y1 - y0;
    var len = Math.sqrt(dx * dx + dy * dy) || 1;
    var nx = -dy / len, ny = dx / len;
    var mx = (x0 + x1) / 2 + nx * bow;
    var my = (y0 + y1) / 2 + ny * bow;
    return 'M' + n(x0 + nx * w0 / 2) + ' ' + n(y0 + ny * w0 / 2) +
      ' Q' + n(mx + nx * w1 * .45) + ' ' + n(my + ny * w1 * .45) + ' ' + n(x1 + nx * w1 / 2) + ' ' + n(y1 + ny * w1 / 2) +
      ' L' + n(x1 - nx * w1 / 2) + ' ' + n(y1 - ny * w1 / 2) +
      ' Q' + n(mx - nx * w1 * .45) + ' ' + n(my - ny * w1 * .45) + ' ' + n(x0 - nx * w0 / 2) + ' ' + n(y0 - ny * w0 / 2) + ' Z';
  }

  /* 肩甲穹顶 */
  function cap(cx, cy, rx, ry, drop) {
    return 'M' + n(cx - rx) + ' ' + n(cy) +
      ' A' + n(rx) + ' ' + n(ry) + ' 0 0 1 ' + n(cx + rx) + ' ' + n(cy) +
      ' L' + n(cx + rx * .9) + ' ' + n(cy + drop) +
      ' A' + n(rx * .9) + ' ' + n(ry * .9) + ' 0 0 0 ' + n(cx - rx * .9) + ' ' + n(cy + drop) + ' Z';
  }

  /* 肩甲：硬边梯形护肩，上缘近水平、外缘垂直、下缘斜切 */
  function pauldron(cx, cy, w, h, side) {
    var s = side;
    var outX = cx + s * w;              /* 外缘 */
    var inX = cx - s * w * .52;         /* 内缘 */
    var topY = cy - h * .30;            /* 上缘 */
    var botY = cy + h * .44;            /* 下缘外角 */
    var inBotY = cy + h * .30;          /* 下缘内角 */
    return 'M' + n(inX) + ' ' + n(cy - h * .04) +
      ' L' + n(cx + s * w * .30) + ' ' + n(topY) +
      ' L' + n(outX) + ' ' + n(topY + h * .12) +
      ' L' + n(outX + s * w * .04) + ' ' + n(botY) +
      ' L' + n(cx + s * w * .26) + ' ' + n(inBotY + h * .06) +
      ' L' + n(inX) + ' ' + n(inBotY) +
      ' Z';
  }

  /* ============================================================
     DEFS
     ============================================================ */
  function defs(c) {
    var u = c.uid;
    function lg(id, stops, x1, y1, x2, y2) {
      return '<linearGradient id="' + u + '-' + id + '" x1="' + (x1 == null ? .1 : x1) +
        '" y1="' + (y1 == null ? 0 : y1) + '" x2="' + (x2 == null ? .9 : x2) +
        '" y2="' + (y2 == null ? 1 : y2) + '">' +
        stops.map(function (s, i) {
          return '<stop offset="' + (s[0] != null ? s[0] : (i / (stops.length - 1)).toFixed(2)) +
            '" stop-color="' + s[1] + '"' + (s[2] != null ? ' stop-opacity="' + s[2] + '"' : '') + '/>';
        }).join('') + '</linearGradient>';
    }
    function rg(id, stops, cx, cy, r) {
      return '<radialGradient id="' + u + '-' + id + '" cx="' + (cx || .5) + '" cy="' + (cy || .5) +
        '" r="' + (r || .5) + '">' +
        stops.map(function (s) {
          return '<stop offset="' + s[0] + '" stop-color="' + s[1] +
            '" stop-opacity="' + (s[2] == null ? 1 : s[2]) + '"/>';
        }).join('') + '</radialGradient>';
    }

    return '<defs>' +
      lg('cloth', [[0, c.robe[0]], [.26, c.robe[1]], [.68, c.robe[2]], [1, c.robe[3] || c.robe[2]]], .05, 0, .95, .8) +
      lg('armor', [[0, c.plate[0]], [.11, c.plate[1]], [.45, c.plate[2]], [.86, c.plate[3]], [1, '#04070a']], .05, 0, .95, .9) +
      lg('armor2', [[0, c.plate2[0]], [.3, c.plate2[1]], [1, c.plate2[2]]], .06, 0, .94, .95) +
      lg('gold', [[0, c.accent[0]], [.14, c.accent[1]], [.5, c.accent[2]], [1, c.accent[3]]], .1, 0, .9, 1) +
      lg('blade', [[0, '#ffffff'], [.09, c.blade[0]], [.38, c.blade[1]], [.74, c.blade[2]], [1, c.blade[3]]], 0, 0, 1, .95) +
      lg('skin', [[0, c.skin[0]], [.48, c.skin[1]], [1, c.skin[2]]], .2, 0, .9, 1) +
      lg('leg', [[0, c.leg[0]], [.28, c.leg[1]], [1, c.leg[2]]], .05, 0, .95, .7) +
      lg('cape', [[0, c.cape[0]], [.4, c.cape[1]], [1, c.cape[2]]], .25, 0, .8, 1) +
      lg('hair', [[0, c.hair2], [.42, c.hair], [1, '#000']], .2, 0, .8, 1) +
      rg('ground', [[0, c.glow, .28], [.42, c.glow, .09], [1, c.glow, 0]]) +
      lg('rim', [[0, c.rim, .75], [.55, c.rim, .22], [1, c.rim, 0]], 0, 0, 0, 1) +
      '</defs>';
  }

  /* ============================================================
     披风
     ============================================================ */
  function cape(c) {
    if (!c.hasCape) return '';
    var u = c.uid;
    return [
      '<path d="M212 240 C184 320 166 440 170 562 C174 668 188 764 208 838 L300 838 C270 778 254 680 256 570 C258 444 272 322 298 246 Z" fill="url(#' + u + '-cape)" opacity=".92"/>',
      '<path d="M228 248 C206 326 192 440 196 556 C200 652 210 744 226 826 L288 826 C264 770 252 678 254 568 C256 448 268 330 290 252 Z" fill="' + c.cape[2] + '" opacity=".5"/>',
      '<path d="M212 240 C184 320 166 440 170 562 C174 668 188 764 208 838" stroke="' + c.capeEdge + '" stroke-width="1.6" opacity=".34" fill="none"/>',
      '<path d="M298 246 C272 322 258 444 256 570 C254 680 270 778 300 838" stroke="' + c.capeEdge + '" stroke-width="1.3" opacity=".24" fill="none"/>',
      '<g stroke="' + c.capeDark + '" stroke-width="2" opacity=".35" fill="none">',
        '<path d="M198 330 C180 438 174 558 186 686"/>',
        '<path d="M222 338 C206 442 202 564 212 692"/>',
        '<path d="M266 326 C254 432 252 554 262 678"/>',
      '</g>',
      '<path d="M212 240 C184 320 166 440 170 562 C174 668 188 764 208 838 L222 836 C206 766 194 672 192 560 C190 440 206 322 230 248 Z" fill="#ffffff" opacity=".045"/>'
    ].join('');
  }

  /* ============================================================
     腿
     ============================================================ */
  function legs(c) {
    var u = c.uid;
    var out = [];

    /* 后腿（画面右，承重） */
    out.push('<path d="' + limb(314, 500, 318, A.kneeY, 74, 52, -2) + '" fill="url(#' + u + '-leg)"/>');
    out.push('<path d="' + limb(318, A.kneeY, 322, A.ankleY, 52, 29, 4) + '" fill="' + c.legDark + '"/>');
    out.push('<path d="' + limb(319, 712, 322, 848, 48, 32, 2) + '" fill="url(#' + u + '-armor2)"/>');
    out.push('<path d="M322 724 L325 842" stroke="' + c.plateLine + '" stroke-width="1.1" opacity=".28"/>');
    /* 膝甲 */
    out.push('<path d="M294 658 C294 645 303 638 316 638 C329 638 338 645 338 658 L338 696 C338 708 329 714 316 714 C303 714 294 708 294 696 Z" fill="url(#' + u + '-armor2)"/>');
    out.push('<path d="M300 652 C305 645 310 642 316 642" stroke="' + c.hi + '" stroke-width="1.5" opacity=".34" fill="none"/>');
    /* 靴 */
    out.push('<path d="M302 844 C302 838 306 834 313 834 L330 834 C337 834 342 838 342 845 L346 866 C347 877 341 884 331 884 L309 884 C300 884 296 877 297 868 Z" fill="' + c.boot + '"/>');
    out.push('<path d="M303 857 L345 857" stroke="' + c.hi + '" stroke-width="1.1" opacity=".22"/>');

    /* 前腿（画面左，虚点，外八） */
    out.push('<path d="' + limb(250, 500, 242, A.kneeY, 76, 54, -4) + '" fill="url(#' + u + '-leg)"/>');
    out.push('<path d="' + limb(242, A.kneeY, 230, A.ankleY, 54, 30, -6) + '" fill="' + c.legDark2 + '"/>');
    out.push('<path d="' + limb(241, 710, 230, 846, 50, 33, -3) + '" fill="url(#' + u + '-armor2)"/>');
    out.push('<path d="M233 722 L227 840" stroke="' + c.plateLine + '" stroke-width="1.2" opacity=".38"/>');
    out.push('<path d="M214 654 C214 639 225 632 240 632 C255 632 266 639 266 654 L266 694 C266 708 255 716 240 716 C225 716 214 708 214 694 Z" fill="url(#' + u + '-armor2)"/>');
    out.push('<path d="M221 648 C227 640 234 636 242 636" stroke="' + c.hi + '" stroke-width="1.8" opacity=".46" fill="none"/>');
    out.push('<path d="M212 842 C212 836 216 832 223 832 L240 832 C247 832 252 836 252 843 L258 866 C259 877 253 884 243 884 L219 884 C210 884 206 877 207 868 Z" fill="' + c.boot + '"/>');
    out.push('<path d="M213 855 L257 855" stroke="' + c.hi + '" stroke-width="1.3" opacity=".28"/>');
    out.push('<path d="M208 876 L259 876 L261 884 L206 884 Z" fill="' + c.glow + '" opacity=".24"/>');
    out.push('<path d="M300 876 L347 876 L349 884 L298 884 Z" fill="' + c.glow + '" opacity=".13"/>');

    return out.join('');
  }

  /* ============================================================
     甲裙：三段甲带，每段下缘外扩并压暗，形成清晰的层
     ============================================================ */
  function skirt(c) {
    var u = c.uid;

    if (c.skirtStyle === 'robe') {
      /* 长袍：从腰到脚踝，A 字形外扩，下摆有布料厚度 */
      var topL = CX - 76, topR = CX + 76, botL = CX - 104, botR = CX + 104;
      var robe = 'M' + topL + ' 452 C' + (topL - 16) + ' 560 ' + (botL - 4) + ' 730 ' + botL + ' 838 L' + botR + ' 838 C' + (botR + 4) + ' 730 ' + (topR + 16) + ' 560 ' + topR + ' 452 Z';
      return [
        '<path d="' + robe + '" fill="url(#' + u + '-cloth)"/>',
        /* 前片：更亮，收窄，制造前后层次 */
        '<path d="M' + (CX - 50) + ' 462 C' + (CX - 62) + ' 570 ' + (CX - 68) + ' 720 ' + (CX - 66) + ' 834 L' + (CX + 66) + ' 834 C' + (CX + 68) + ' 720 ' + (CX + 62) + ' 570 ' + (CX + 50) + ' 462 Z" fill="' + c.robe[1] + '"/>',
        '<path d="M' + (CX - 50) + ' 462 C' + (CX - 62) + ' 570 ' + (CX - 68) + ' 720 ' + (CX - 66) + ' 834 L' + (CX + 66) + ' 834 C' + (CX + 68) + ' 720 ' + (CX + 62) + ' 570 ' + (CX + 50) + ' 462 Z" fill="#fff" opacity=".035"/>',
        /* 褶皱：越往下越张开 */
        '<g stroke="' + c.lineDark + '" stroke-width="2" opacity=".38" fill="none">',
          '<path d="M256 474 C246 580 240 716 244 832"/>',
          '<path d="M280 474 L280 834"/>',
          '<path d="M304 474 C314 580 320 716 316 832"/>',
          '<path d="M214 474 C198 580 190 716 194 836"/>',
          '<path d="M346 474 C362 580 370 716 366 836"/>',
        '</g>',
        /* 下摆厚度：一条暗边 + 一条高光 */
        '<path d="M' + botL + ' 838 L' + botR + ' 838" stroke="#000" stroke-width="4" opacity=".5"/>',
        '<path d="M' + botL + ' 831 L' + botR + ' 831" stroke="' + c.accent[2] + '" stroke-width="2" opacity=".4"/>',
        /* 左侧主光 */
        '<path d="M' + topL + ' 452 C' + (topL - 16) + ' 560 ' + (botL - 4) + ' 730 ' + botL + ' 838 L' + (botL + 22) + ' 838 C' + (botL + 18) + ' 730 ' + (topL + 8) + ' 560 ' + (topL + 14) + ' 452 Z" fill="#ffffff" opacity=".055"/>'
      ].join('');
    }

    var out = [];
    /* 三段甲带：每段独立受光，下缘暗缝分开 */
    var bands = [
      { y0: 452, y1: 496, grow: 2 },
      { y0: 496, y1: 544, grow: 8 },
      { y0: 544, y1: 592, grow: 15 }
    ];
    bands.forEach(function (b, i) {
      /* 带体：越往下越亮一点点，制造「一片片叠起来」的层次 */
      out.push('<path d="' + slice(b.y0, b.y1, 0, b.grow) + '" fill="' + c.robe[1] + '"/>');
      out.push('<path d="' + slice(b.y0, b.y1, 0, b.grow) + '" fill="url(#' + u + '-cloth)" opacity="' + (0.55 - i * 0.14) + '"/>');
      var wT = widthAt(b.y0) + b.grow, wB = widthAt(b.y1) + b.grow;
      [-1, 1].forEach(function (k) {
        out.push('<path d="M' + n(CX + wT * k / 2.9) + ' ' + b.y0 + ' L' + n(CX + wB * k / 2.9) + ' ' + b.y1 +
          '" stroke="#000" stroke-width="1.6" opacity=".34"/>');
      });
      /* 下缘：暗缝 */
      out.push('<path d="' + slice(b.y1 - 10, b.y1, 0, b.grow) + '" fill="#000" opacity=".62"/>');
      /* 下缘高光 */
      out.push('<path d="' + slice(b.y1 - 13, b.y1 - 10, 0, b.grow) + '" fill="' + c.hi + '" opacity=".3"/>');
      /* 上一片压下来的投影 */
      if (i > 0) out.push('<path d="' + slice(b.y0, b.y0 + 8, 0, b.grow) + '" fill="#000" opacity=".3"/>');
    });

    /* 前中一片，压在最上层 */
    out.push('<path d="M258 452 L302 452 L308 592 L252 592 Z" fill="' + c.robe[1] + '"/>');
    out.push('<path d="M258 452 L302 452" stroke="' + c.hi + '" stroke-width="1.4" opacity=".34"/>');
    out.push('<path d="M252 592 L308 592" stroke="#000" stroke-width="2.4" opacity=".7"/>');
    out.push('<path d="M252 584 L308 584" stroke="' + c.hi + '" stroke-width="1.2" opacity=".24"/>');
    out.push('<path d="M280 460 L281 586" stroke="#000" stroke-width="1.4" opacity=".26"/>');
    out.push('<circle cx="280" cy="476" r="3.2" fill="url(#' + u + '-gold)"/>');
    out.push('<circle cx="280" cy="566" r="2.8" fill="url(#' + u + '-gold)" opacity=".75"/>');

    return out.join('');
  }

  /* ============================================================
     躯干：布身 + 胸甲 + 腹甲
     ============================================================ */
  function torso(c) {
    var u = c.uid;
    return [
      '<path d="' + slice(236, 520) + '" fill="url(#' + u + '-cloth)"/>',
      '<path d="M292 238 C324 246 342 288 340 344 C338 398 334 444 330 484 L326 520 L306 520 C316 476 320 430 318 382 C316 318 306 264 288 244 Z" fill="' + c.shade + '" opacity=".32"/>',

      /* 胸甲 */
      '<path d="' + slice(240, 384, 2) + '" fill="url(#' + u + '-armor)"/>',
      '<path d="' + slice(240, 250, 2) + '" fill="' + c.plate[1] + '"/>',
      '<path d="M180 250 C198 238 228 234 280 234 C332 234 362 238 380 250" stroke="' + c.hi + '" stroke-width="1.9" opacity=".42" fill="none"/>',
      /* 胸肌块 */
      '<path d="M198 264 C218 254 246 250 276 250 L276 328 C244 332 216 326 200 314 Z" fill="' + c.plate[1] + '" opacity=".4"/>',
      '<path d="M362 264 C342 254 314 250 284 250 L284 328 C316 332 344 326 360 314 Z" fill="' + c.plate[3] + '" opacity=".4"/>',
      '<path d="M280 240 L280 384" stroke="' + c.lineDark + '" stroke-width="2.2" opacity=".45"/>',
      /* 冷光缝 */
      '<path d="M226 296 L254 290" stroke="' + c.glow + '" stroke-width="2.1" opacity=".42"/>',
      '<path d="M306 290 L334 296" stroke="' + c.glow + '" stroke-width="2.1" opacity=".2"/>',
      '<path d="' + slice(376, 384, 2) + '" fill="' + c.lineDark + '" opacity=".55"/>',

      /* 腹甲两段 */
      '<path d="' + slice(384, 410, 1) + '" fill="url(#' + u + '-armor2)"/>',
      '<path d="' + slice(410, 434, 1) + '" fill="url(#' + u + '-armor2)"/>',
      '<path d="' + slice(384, 390, 1) + '" fill="' + c.lineDark + '" opacity=".45"/>',
      '<path d="' + slice(408, 414, 1) + '" fill="' + c.lineDark + '" opacity=".45"/>',
      '<path d="M218 392 L246 390" stroke="' + c.hi + '" stroke-width="1.1" opacity=".26"/>',
      '<path d="M222 418 L250 416" stroke="' + c.hi + '" stroke-width="1" opacity=".2"/>'
    ].join('');
  }

  /* ---------- 护心镜 ---------- */
  function medallion(c) {
    if (c.hasMedallion === false) return '';
    var u = c.uid;
    return [
      '<path d="M262 300 C270 292 290 292 298 300 C305 308 303 324 291 331 L280 336 L269 331 C257 324 255 308 262 300 Z" fill="url(#' + u + '-gold)"/>',
      '<path d="M266 302 C272 296 288 296 294 302 C299 308 297 320 289 325 L280 329 L271 325 C263 320 261 308 266 302 Z" fill="' + c.accentDark + '" opacity=".42"/>',
      '<circle cx="280" cy="312" r="5.4" fill="' + c.accentDark + '"/>',
      '<circle cx="280" cy="312" r="2.2" fill="' + c.accentHi + '"/>',
      '<path d="M266 300 C272 294 288 294 294 300" stroke="' + c.accentHi + '" stroke-width="1.4" opacity=".55" fill="none"/>'
    ].join('');
  }

  /* ---------- 腰带 ---------- */
  function belt(c) {
    var u = c.uid;
    return [
      '<path d="' + slice(430, 462, 0) + '" fill="url(#' + u + '-gold)"/>',
      '<path d="' + slice(430, 435, 0) + '" fill="' + c.accentHi + '" opacity=".42"/>',
      '<path d="' + slice(457, 462, 0) + '" fill="' + c.accentDark + '" opacity=".5"/>',
      '<path d="M266 434 L294 434 L292 466 L268 466 Z" fill="url(#' + u + '-armor2)"/>',
      '<path d="M266 434 L294 434" stroke="' + c.accentHi + '" stroke-width="1.3" opacity=".6"/>',
      '<path d="M270 450 L290 450" stroke="' + c.accentDark + '" stroke-width="1.5" opacity=".75"/>'
    ].join('');
  }

  /* ============================================================
     肩甲：贴住肩头的穹顶，不外扩
     ============================================================ */
  function shoulders(c) {
    var u = c.uid;
    var out = [];

    if (c.spikes) {
      out.push('<path d="M178 250 L148 212 L194 236 Z" fill="url(#' + u + '-armor2)"/>');
      out.push('<path d="M382 242 L412 204 L366 228 Z" fill="url(#' + u + '-armor2)"/>');
    }

    /* 左肩（主光） */
    out.push('<path d="' + pauldron(184, 264, 46, 74, -1) + '" fill="url(#' + u + '-armor2)"/>');
    /* 第二层叠片 */
    out.push('<path d="M144 290 C154 314 172 324 196 320 L196 300 C176 302 158 298 148 290 Z" fill="' + c.plate2[1] + '"/>');
    out.push('<path d="M149 322 C159 342 176 350 197 344 L197 328 C178 332 162 328 152 322 Z" fill="' + c.plate2[2] + '"/>');
    out.push('<path d="M146 292 C160 308 178 314 196 310" stroke="' + c.lineDark + '" stroke-width="1.6" opacity=".42" fill="none"/>');
    out.push('<path d="M152 324 C164 340 180 346 197 342" stroke="' + c.lineDark + '" stroke-width="1.4" opacity=".34" fill="none"/>');
    out.push('<path d="M184 230 C170 232 156 240 148 254" stroke="' + c.hi + '" stroke-width="1.8" opacity=".34" fill="none"/>');
    out.push('<path d="M148 308 C160 328 178 336 197 330" stroke="' + c.glow + '" stroke-width="1.4" opacity=".24" fill="none"/>');
    out.push('<circle cx="180" cy="270" r="3" fill="url(#' + u + '-gold)"/>');

    /* 右肩（暗面） */
    out.push('<path d="' + pauldron(376, 262, 43, 70, 1) + '" fill="url(#' + u + '-armor2)"/>');
    out.push('<path d="M412 286 C404 308 388 318 364 314 L364 294 C384 296 400 292 408 286 Z" fill="' + c.plate2[1] + '"/>');
    out.push('<path d="M408 318 C398 338 382 346 364 340 L364 324 C382 328 398 324 404 318 Z" fill="' + c.plate2[2] + '"/>');
    out.push('<path d="M410 288 C398 304 382 310 364 306" stroke="' + c.lineDark + '" stroke-width="1.4" opacity=".36" fill="none"/>');
    out.push('<path d="M405 320 C393 336 379 342 364 338" stroke="' + c.lineDark + '" stroke-width="1.2" opacity=".28" fill="none"/>');
    out.push('<path d="M404 304 C392 324 376 332 364 326" stroke="' + c.glow + '" stroke-width="1.2" opacity=".14" fill="none"/>');
    out.push('<path d="M376 228 C390 230 404 238 412 252" stroke="' + c.shade + '" stroke-width="1.7" opacity=".34" fill="none"/>');

    return out.join('');
  }

  /* ============================================================
     手臂
     ============================================================ */
  function arms(c) {
    var u = c.uid;
    var out = [];

    /* 左臂：肩 182 → 肘 176 → 腕 182 */
    out.push('<path d="' + limb(184, 288, 176, 440, 54, 44, -7) + '" fill="url(#' + u + '-cloth)"/>');
    out.push('<path d="' + limb(183, 300, 176, 432, 48, 42, -5) + '" fill="url(#' + u + '-armor2)" opacity=".9"/>');
    out.push('<path d="M180 314 C173 342 171 376 174 406" stroke="' + c.hi + '" stroke-width="1.6" opacity=".3" fill="none"/>');
    out.push('<path d="M160 428 C156 444 162 458 176 464 L196 462 L196 426 Z" fill="' + c.plate2[2] + '"/>');
    out.push('<path d="' + limb(176, 456, 182, 562, 42, 32, -3) + '" fill="url(#' + u + '-armor2)"/>');
    out.push('<path d="M174 468 L178 552" stroke="' + c.plateLine + '" stroke-width="1.2" opacity=".34"/>');
    out.push('<path d="M164 554 L198 558 L198 570 L164 566 Z" fill="url(#' + u + '-gold)" opacity=".78"/>');

    /* 右臂：肩 378 → 肘 386 → 腕 380 */
    out.push('<path d="' + limb(376, 286, 386, 440, 52, 42, 8) + '" fill="url(#' + u + '-cloth)"/>');
    out.push('<path d="' + limb(377, 298, 386, 432, 46, 40, 6) + '" fill="url(#' + u + '-armor2)" opacity=".9"/>');
    out.push('<path d="M384 312 C391 340 393 374 390 404" stroke="' + c.hi + '" stroke-width="1" opacity=".16" fill="none"/>');
    out.push('<path d="M404 428 C408 444 402 458 388 464 L368 462 L368 426 Z" fill="' + c.plate2[2] + '"/>');
    out.push('<path d="' + limb(386, 456, 380, 562, 40, 30, 3) + '" fill="url(#' + u + '-armor2)"/>');
    out.push('<path d="M388 468 L384 552" stroke="' + c.plateLine + '" stroke-width="1.1" opacity=".25"/>');
    out.push('<path d="M366 554 L400 558 L400 570 L366 566 Z" fill="url(#' + u + '-gold)" opacity=".64"/>');

    return out.join('');
  }

  /* ---------- 手 ---------- */
  /* 长兵器：右手要握在杆上 */
  function holdsPole(c) {
    return c.weapon === 'spear' || c.weapon === 'glaive' || c.weapon === 'halberd';
  }

  function hands(c) {
    var u = c.uid;
    var out = [];

    /* 左手：空握拳 */
    out.push('<path d="M164 568 C159 563 160 554 168 551 L186 546 C196 544 203 549 205 558 L207 582 C208 593 202 601 191 602 L172 603 C162 603 156 596 156 586 Z" fill="url(#' + u + '-skin)"/>');
    out.push('<g stroke="' + c.skin[2] + '" stroke-width="1.1" opacity=".34" fill="none">' +
      '<path d="M166 574 L203 569"/>' +
      '<path d="M165 586 L204 581"/>' +
      '<path d="M178 547 L176 600"/>' +
      '</g>');
    out.push('<path d="M162 574 C155 576 152 583 154 590 C156 597 163 600 170 598" stroke="' + c.skin[1] + '" stroke-width="4.4" stroke-linecap="round" fill="none"/>');

    if (holdsPole(c)) {
      /* 右手握杆：拳心正对杆（杆中心 x≈398），手指弧线绕过杆身 */
      out.push('<path d="M420 566 C426 560 425 550 416 546 L396 541 C384 539 376 545 374 555 L372 582 C371 594 378 603 390 604 L410 605 C421 605 428 597 428 586 Z" fill="url(#' + u + '-skin)"/>');
      /* 手指绕过杆：三道弧线跨过杆身 */
      out.push('<g stroke="' + c.skin[2] + '" stroke-width="2.4" opacity=".55" fill="none" stroke-linecap="round">' +
        '<path d="M376 556 C383 551 392 551 399 555"/>' +
        '<path d="M375 569 C382 564 391 564 399 568"/>' +
        '<path d="M374 582 C381 577 390 577 399 581"/>' +
        '</g>');
      /* 杆上的一点高光，强调被握住 */
      out.push('<path d="M395 548 L398 600" stroke="#ffffff" stroke-width="2" opacity=".12"/>');
      out.push('<path d="M422 572 C429 574 432 582 430 589 C428 596 420 599 412 597" stroke="' + c.skin[1] + '" stroke-width="4.2" stroke-linecap="round" fill="none"/>');
    } else {
      /* 右手空握 */
      out.push('<path d="M396 566 C401 561 400 552 392 549 L374 544 C364 542 357 547 355 556 L353 580 C352 591 358 599 369 600 L388 601 C398 601 404 594 404 584 Z" fill="url(#' + u + '-skin)"/>');
      out.push('<g stroke="' + c.skin[2] + '" stroke-width="1.1" opacity=".3" fill="none">' +
        '<path d="M394 572 L358 567"/>' +
        '<path d="M395 584 L357 579"/>' +
        '</g>');
    }
    return out.join('');
  }

  /* ============================================================
     头部：7.5 头身，头高 106
     ============================================================ */
  function head(c) {
    var u = c.uid;

    var beard = '';
    if (c.beard === 'long') {
      beard = [
        '<path d="M242 182 C234 234 240 284 260 326 C267 340 273 349 280 356 C287 349 293 340 300 326 C320 284 326 234 318 182 C308 202 252 202 242 182 Z" fill="url(#' + u + '-hair)"/>',
        '<path d="M251 194 C247 238 253 278 266 310 C272 322 276 328 280 333 C284 328 288 322 294 310 C307 278 313 238 309 194 C300 210 260 210 251 194 Z" fill="' + c.hair2 + '"/>',
        '<g stroke="' + c.hair3 + '" stroke-width=".9" opacity=".32" fill="none">',
          '<path d="M259 208 L255 272"/><path d="M269 212 L267 304"/>',
          '<path d="M280 214 L280 331"/>',
          '<path d="M291 212 L293 304"/><path d="M301 208 L305 272"/>',
        '</g>',
        '<path d="M266 176 C273 183 278 185 280 181 C282 185 287 183 294 176" stroke="' + c.hair + '" stroke-width="4.6" stroke-linecap="round" fill="none"/>'
      ].join('');
    } else if (c.beard === 'short') {
      beard = [
        '<path d="M244 180 C240 214 246 240 262 264 C268 273 274 279 280 282 C286 279 292 273 298 264 C314 240 320 214 316 180 C306 198 254 198 244 180 Z" fill="url(#' + u + '-hair)"/>',
        '<path d="M251 188 C249 212 253 234 264 252 C270 261 274 265 280 268 C286 265 290 261 296 252 C307 234 311 212 309 188 C300 204 260 204 251 188 Z" fill="' + c.hair2 + '"/>',
        '<path d="M266 174 C273 181 278 183 280 179 C282 183 287 181 294 174" stroke="' + c.hair + '" stroke-width="4.6" stroke-linecap="round" fill="none"/>'
      ].join('');
    } else if (c.beard === 'goatee') {
      beard = [
        '<path d="M263 190 C259 215 265 236 280 254 C295 236 301 215 297 190 C291 205 269 205 263 190 Z" fill="url(#' + u + '-hair)"/>',
        '<path d="M259 172 C267 179 274 181 280 177 C286 181 293 179 301 172" stroke="' + c.hair + '" stroke-width="4.2" stroke-linecap="round" fill="none"/>'
      ].join('');
    }

    var hairBack = '';
    if (c.hairStyle === 'long') {
      hairBack = [
        '<path d="M232 140 C225 186 222 230 227 268 L243 263 C238 230 240 190 245 150 Z" fill="url(#' + u + '-hair)"/>',
        '<path d="M328 140 C335 186 338 230 333 268 L317 263 C322 230 320 190 315 150 Z" fill="url(#' + u + '-hair)"/>'
      ].join('');
    }

    var headgear = '';
    var h = c.headgear;
    if (h === 'helmet') {
      headgear = [
        '<path d="M234 138 C234 100 251 78 280 78 C309 78 326 100 326 138 Z" fill="url(#' + u + '-armor2)"/>',
        '<path d="M276 82 L284 82 L286 138 L274 138 Z" fill="url(#' + u + '-gold)" opacity=".72"/>',
        '<path d="M237 130 C237 102 252 84 274 80" stroke="' + c.hi + '" stroke-width="2.1" opacity=".42" fill="none"/>',
        '<path d="M226 134 C232 126 246 122 280 122 C314 122 328 126 334 134 L338 152 C330 160 314 164 280 164 C246 164 230 160 222 152 Z" fill="' + c.plate[1] + '"/>',
        '<path d="M228 136 C236 128 248 124 280 124 C312 124 324 128 332 136" stroke="' + c.hi + '" stroke-width="1.6" opacity=".46" fill="none"/>',
        '<path d="M222 152 C230 160 246 164 280 164 C314 164 330 160 338 152" stroke="' + c.lineDark + '" stroke-width="2" opacity=".65" fill="none"/>',
        '<path d="M280 122 L280 168 L271 168 L271 122 Z" fill="' + c.plate[3] + '" opacity=".65"/>',
        '<path d="M269 78 L291 78 L286 56 L274 56 Z" fill="url(#' + u + '-gold)"/>',
        '<circle cx="280" cy="52" r="6.4" fill="url(#' + u + '-gold)"/>',
        c.plume ? '<path d="M278 46 C266 16 288 -10 322 0 C296 10 284 30 290 48 Z" fill="url(#' + u + '-gold)"/>' : '',
        c.plume ? '<path d="M282 42 C274 18 286 0 306 4" stroke="' + c.accentHi + '" stroke-width="1.4" opacity=".42" fill="none"/>' : '',
        '<path d="M228 140 C220 170 222 196 232 216 L247 209 C239 192 235 168 237 140 Z" fill="' + c.plate2[2] + '"/>',
        '<path d="M332 140 C340 170 338 196 328 216 L313 209 C321 192 325 168 323 140 Z" fill="' + c.plate2[2] + '"/>',
        '<path d="M232 146 C228 170 230 192 237 209" stroke="' + c.hi + '" stroke-width="1.2" opacity=".26" fill="none"/>'
      ].join('');
    } else if (h === 'crown') {
      headgear = [
        '<path d="M234 138 C234 100 251 80 280 80 C309 80 326 100 326 138 Z" fill="url(#' + u + '-armor2)"/>',
        '<path d="M226 132 L334 132 L334 152 L226 152 Z" fill="url(#' + u + '-gold)"/>',
        '<path d="M228 134 L332 134" stroke="' + c.accentHi + '" stroke-width="1.5" opacity=".55"/>',
        '<path d="M265 80 L280 42 L295 80 Z" fill="url(#' + u + '-gold)"/>',
        '<circle cx="280" cy="40" r="6" fill="' + c.accentHi + '"/>',
        '<path d="M239 78 L255 48 L271 78 Z" fill="url(#' + u + '-gold)" opacity=".72"/>',
        '<path d="M289 78 L305 48 L321 78 Z" fill="url(#' + u + '-gold)" opacity=".72"/>'
      ].join('');
    } else if (h === 'hat') {
      headgear = [
        '<path d="M236 126 C236 98 253 82 280 82 C307 82 324 98 324 126 Z" fill="url(#' + u + '-cloth)"/>',
        '<path d="M242 122 C242 102 257 90 280 90 C303 90 318 102 318 122 Z" fill="' + c.shade + '" opacity=".22"/>',
        '<path d="M230 124 L330 124 L334 144 L226 144 Z" fill="url(#' + u + '-gold)"/>',
        '<path d="M230 126 L330 126" stroke="' + c.accentHi + '" stroke-width="1.3" opacity=".55"/>',
        '<path d="M271 84 C271 68 289 68 289 84 Z" fill="url(#' + u + '-gold)"/>',
        '<path d="M280 74 L280 54" stroke="url(#' + u + '-gold)" stroke-width="2.2"/>',
        '<circle cx="280" cy="50" r="4" fill="' + c.accentHi + '"/>',
        '<path d="M232 142 C224 164 224 188 230 208 L241 205 C237 186 237 166 243 144 Z" fill="' + c.robe[1] + '"/>',
        '<path d="M328 142 C336 164 336 188 330 208 L319 205 C323 186 323 166 317 144 Z" fill="' + c.robe[1] + '"/>',
        '<path d="M236 132 C232 160 234 182 239 197 L248 192 C243 177 241 158 243 134 Z" fill="url(#' + u + '-hair)"/>',
        '<path d="M324 132 C328 160 326 182 321 197 L312 192 C317 177 319 158 317 134 Z" fill="url(#' + u + '-hair)"/>'
      ].join('');
    } else if (h === 'hood') {
      headgear = [
        '<path d="M224 148 C224 96 248 74 280 74 C312 74 336 96 336 148 C336 170 330 188 322 200 L238 200 C230 188 224 170 224 148 Z" fill="url(#' + u + '-cloth)"/>',
        '<path d="M245 148 C245 116 260 98 280 98 C300 98 315 116 315 148 L315 176 L245 176 Z" fill="' + c.shade + '" opacity=".5"/>',
        '<path d="M224 148 C224 96 248 74 280 74" stroke="' + c.hi + '" stroke-width="1.9" opacity=".36" fill="none"/>'
      ].join('');
    }

    var faceShade = c.hooded ? '' :
      '<path d="M280 104 C301 104 316 120 316 146 L314 184 C312 208 299 224 280 224 Z" fill="' + c.skin[2] + '" opacity=".11"/>';

    return [
      hairBack,
      /* 脖子 */
      '<path d="' + limb(280, 190, 280, 248, 36, 48, 0) + '" fill="' + c.skin[1] + '"/>',
      '<path d="M263 190 L297 190 L295 206 L265 206 Z" fill="' + c.skin[2] + '" opacity=".46"/>',
      /* 脸 */
      '<path d="M240 144 C240 114 255 96 280 96 C305 96 320 114 320 144 L317 176 C316 202 301 220 280 220 C259 220 244 202 243 176 Z" fill="url(#' + u + '-skin)"/>',
      faceShade,
      '<path d="M244 160 L266 154" stroke="' + c.brow + '" stroke-width="5" stroke-linecap="round"/>',
      '<path d="M316 160 L294 154" stroke="' + c.brow + '" stroke-width="5" stroke-linecap="round"/>',
      '<path d="M248 174 L266 175" stroke="' + c.eye + '" stroke-width="3" stroke-linecap="round"/>',
      '<path d="M312 174 L294 175" stroke="' + c.eye + '" stroke-width="3" stroke-linecap="round"/>',
      '<circle cx="256" cy="174" r="1.9" fill="' + (c.eyeGlow || '#8df2ff') + '"/>',
      '<circle cx="304" cy="174" r="1.9" fill="' + (c.eyeGlow || '#8df2ff') + '"/>',
      '<path d="M280 172 L276 190 L285 190" stroke="' + c.skin[2] + '" stroke-width="1.4" stroke-linecap="round" fill="none" opacity=".66"/>',
      '<path d="M272 198 L288 198" stroke="' + c.mouth + '" stroke-width="1.9" stroke-linecap="round"/>',
      beard,
      headgear
    ].join('');
  }

  /* ============================================================
     武器
     ============================================================ */
  var WEAPONS = {
    glaive: function (c) {
      var u = c.uid;
      return [
        '<g>',
        '<path d="M168 190 L184 190 L184 892 L168 892 Z" fill="' + c.wpnWood + '"/>',
        '<path d="M171 192 L174 890" stroke="' + c.wpnWood2 + '" stroke-width="2.5" opacity=".48"/>',
        '<path d="M181 192 L182 890" stroke="#000" stroke-width="2" opacity=".28"/>',
        '<g fill="url(#' + u + '-gold)">',
          '<path d="M164 234 L188 234 L188 252 L164 252 Z"/>',
          '<path d="M164 692 L188 692 L188 710 L164 710 Z"/>',
          '<path d="M164 810 L188 810 L188 828 L164 828 Z"/>',
        '</g>',
        '<path d="M184 186 C184 186 172 114 186 62 C200 12 240 -14 288 -2 C246 30 220 86 222 140 C224 182 240 206 262 230 C226 256 190 238 184 186 Z" fill="url(#' + u + '-blade)"/>',
        '<path d="M184 186 C184 186 172 114 186 62 C200 12 240 -14 288 -2 L280 14 C242 6 208 32 196 78 C184 124 194 178 196 198 Z" fill="' + c.blade[3] + '" opacity=".42"/>',
        '<path d="M184 186 C184 186 172 114 186 62 C200 12 240 -14 288 -2" stroke="#ffffff" stroke-width="2.1" opacity=".86" fill="none"/>',
        '<path d="M198 172 C214 128 218 84 204 50" stroke="' + c.blade[3] + '" stroke-width="1.9" opacity=".28" fill="none"/>',
        '<path d="M196 154 C210 134 218 112 208 90 C202 74 190 64 178 58" stroke="' + c.accent[1] + '" stroke-width="2.3" fill="none" opacity=".82"/>',
        '<circle cx="206" cy="90" r="3.4" fill="' + c.accentHi + '"/>',
        '<path d="M164 194 L188 194 L188 268 L164 268 Z" fill="#120c04"/>',
        '<g stroke="#6a4c26" stroke-width="1.9" opacity=".66">',
          '<path d="M164 206 L188 214"/><path d="M164 224 L188 232"/><path d="M164 242 L188 250"/>',
        '</g>',
        '</g>'
      ].join('');
    },

    spear: function (c) {
      var u = c.uid;
      return [
        '<g>',
        '<path d="M390 152 L406 152 L406 892 L390 892 Z" fill="' + c.wpnWood + '"/>',
        '<path d="M393 154 L396 890" stroke="' + c.wpnWood2 + '" stroke-width="2.1" opacity=".44"/>',
        '<path d="M403 154 L404 890" stroke="#000" stroke-width="1.8" opacity=".26"/>',
        '<g fill="url(#' + u + '-gold)">',
          '<path d="M386 180 L410 180 L410 196 L386 196 Z"/>',
          '<path d="M386 712 L410 712 L410 728 L386 728 Z"/>',
        '</g>',
        '<path d="M398 152 L398 70 C398 50 392 34 380 20 C396 30 410 48 416 70 C422 48 436 30 452 20 C440 34 434 50 434 70 L434 152 Z" fill="url(#' + u + '-blade)"/>',
        '<path d="M398 152 L398 70 C398 50 392 34 380 20" stroke="#ffffff" stroke-width="1.9" opacity=".82" fill="none"/>',
        '<path d="M416 144 L416 72" stroke="' + c.blade[3] + '" stroke-width="2" opacity=".32"/>',
        '<path d="M416 138 L416 78" stroke="' + c.blade[0] + '" stroke-width="1" opacity=".55"/>',
        '<path d="M396 160 L396 184" stroke="' + c.accent[1] + '" stroke-width="2.8"/>',
        '<path d="M385 164 C391 152 402 152 408 164 L408 190 C400 196 390 194 385 186 Z" fill="' + c.accent[1] + '" opacity=".82"/>',
        '</g>'
      ].join('');
    },

    bow: function (c) {
      var u = c.uid;
      return [
        '<g>',
        '<path d="M392 160 C460 176 488 244 488 314 C488 384 460 452 392 468" stroke="url(#' + u + '-gold)" stroke-width="8.5" fill="none" stroke-linecap="round"/>',
        '<path d="M392 166 C454 182 480 248 480 314 C480 380 454 446 392 462" stroke="' + c.accentHi + '" stroke-width="2.2" fill="none" opacity=".44"/>',
        '<path d="M392 160 L392 468" stroke="' + c.accent[3] + '" stroke-width="1.5" opacity=".6"/>',
        '<path d="M392 314 L464 314" stroke="' + c.blade[1] + '" stroke-width="3.2"/>',
        '<path d="M464 314 L488 307 L480 314 L488 321 Z" fill="' + c.blade[0] + '"/>',
        '<path d="M394 307 L412 298 L410 307 Z" fill="' + c.accentHi + '" opacity=".66"/>',
        '<path d="M394 321 L412 330 L410 321 Z" fill="' + c.accentHi + '" opacity=".66"/>',
        '</g>'
      ].join('');
    },

    fan: function (c) {
      var u = c.uid;
      return [
        '<g>',
        '<path d="M386 566 L452 288" stroke="' + c.wpnWood + '" stroke-width="6.5" stroke-linecap="round"/>',
        '<path d="M388 562 L450 292" stroke="' + c.wpnWood2 + '" stroke-width="1.9" opacity=".4"/>',
        '<path d="M452 288 C427 236 440 176 486 148 C523 186 525 248 492 292 Z" fill="url(#' + u + '-cloth)"/>',
        '<path d="M452 288 C427 236 440 176 486 148" stroke="' + c.hi + '" stroke-width="1.9" opacity=".46" fill="none"/>',
        '<g stroke="' + c.accent[1] + '" stroke-width="1.5" opacity=".5" fill="none">',
          '<path d="M456 280 C443 240 450 194 484 162"/>',
          '<path d="M467 284 C458 244 465 196 489 168"/>',
          '<path d="M479 288 C475 248 481 202 495 176"/>',
        '</g>',
        '<circle cx="486" cy="148" r="4.8" fill="' + c.accentHi + '"/>',
        '</g>'
      ].join('');
    },

    halberd: function (c) {
      var u = c.uid;
      return [
        '<g>',
        '<path d="M168 210 L184 210 L184 892 L168 892 Z" fill="' + c.wpnWood + '"/>',
        '<path d="M171 212 L174 890" stroke="' + c.wpnWood2 + '" stroke-width="2.1" opacity=".44"/>',
        '<path d="M181 212 L182 890" stroke="#000" stroke-width="1.8" opacity=".26"/>',
        '<g fill="url(#' + u + '-gold)">',
          '<path d="M164 244 L188 244 L188 262 L164 262 Z"/>',
          '<path d="M164 682 L188 682 L188 700 L164 700 Z"/>',
        '</g>',
        '<path d="M176 210 L176 132 C176 110 164 92 148 78 C168 88 182 110 186 134 C190 108 206 88 226 78 C210 92 198 110 198 132 L198 210 Z" fill="url(#' + u + '-blade)"/>',
        '<path d="M176 210 L176 132 C176 110 164 92 148 78" stroke="#ffffff" stroke-width="1.9" opacity=".8" fill="none"/>',
        '<path d="M188 156 L188 122" stroke="' + c.blade[3] + '" stroke-width="1.9" opacity=".3"/>',
        '<path d="M144 154 C128 170 126 194 138 214 C144 198 148 178 156 166 Z" fill="' + c.blade[2] + '" opacity=".82"/>',
        '<path d="M144 154 C128 170 126 194 138 214" stroke="' + c.blade[0] + '" stroke-width="1.3" opacity=".46" fill="none"/>',
        '<path d="M166 214 L194 214 L194 240 L166 240 Z" fill="' + c.accent[1] + '"/>',
        '</g>'
      ].join('');
    }
  };

  /* ---------- 轮廓光 ---------- */
  function rimLight(c) {
    var u = c.uid;
    return [
      '<g stroke="url(#' + u + '-rim)" fill="none" opacity=".5">',
        '<path d="M320 112 C320 100 311 92 300 90" stroke-width="1.9"/>',
        '<path d="M332 140 C338 168 336 194 328 212" stroke-width="1.7"/>',
        '<path d="M378 224 C402 226 424 238 432 258" stroke-width="1.9"/>',
        '<path d="M432 258 C440 284 438 312 426 332" stroke-width="1.7"/>',
        '<path d="M386 440 L380 566" stroke-width="1.5"/>',
        '<path d="M330 484 C338 522 340 570 336 600" stroke-width="1.4" opacity=".38"/>',
        '<path d="M318 500 L320 690" stroke-width="1.4" opacity=".42"/>',
        '<path d="M323 712 L325 844" stroke-width="1.3" opacity=".36"/>',
      '</g>',
      '<g stroke="#ffffff" fill="none" opacity=".1">',
        '<path d="M238 130 C238 102 252 84 272 80" stroke-width="1.9"/>',
        '<path d="M182 226 C158 228 136 240 128 260" stroke-width="1.9"/>',
        '<path d="M180 250 C198 238 228 234 260 234" stroke-width="1.6"/>',
        '<path d="M184 288 L176 440" stroke-width="1.4"/>',
      '</g>'
    ].join('');
  }

  /* ============================================================
     组装
     ============================================================ */
  function render(c) {
    if (!c.uid) { c.uid = 'h' + (++_uid); }
    var p = [];
    p.push('<svg viewBox="0 0 ' + VB.w + ' ' + VB.h + '" fill="none" xmlns="http://www.w3.org/2000/svg">');
    p.push(defs(c));
    p.push('<ellipse cx="280" cy="888" rx="228" ry="34" fill="url(#' + c.uid + '-ground)"/>');
    p.push('<ellipse cx="280" cy="890" rx="132" ry="17" fill="' + c.glow + '" opacity=".07"/>');
    p.push(cape(c));
    p.push(legs(c));
    p.push(skirt(c));
    p.push(torso(c));
    p.push(medallion(c));
    p.push(belt(c));
    p.push(arms(c));
    p.push(shoulders(c));
    if (WEAPONS[c.weapon]) p.push(WEAPONS[c.weapon](c));
    p.push(hands(c));
    /* 头部整体缩到 7.2 头身：以颈根为基准点缩小 */
    p.push('<g transform="translate(280 244) scale(.76) translate(-280 -244)">');
    p.push(head(c));
    p.push('</g>');
    p.push('</svg>');
    return p.join('');
  }

  global.HeroKit = { render: render, A: A, BODY: BODY };
})(window);
