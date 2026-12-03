/* ============================================================
   乱世烽火 · SCENE KIT
   生成 1920×1080 场景概念图（分层：天 / 远景 / 中景 / 地面 / 前景）
   ============================================================ */
(function (global) {
  'use strict';

  var _uid = 0;

  function svg(inner) {
    return '<svg viewBox="0 0 1920 1080" fill="none" preserveAspectRatio="none" xmlns="http://www.w3.org/2000/svg">' + inner + '</svg>';
  }

  /* ---------- 通用：暗角 ---------- */
  function vignette(uid) {
    return '<rect width="1920" height="1080" fill="url(#' + uid + '-vig)"/>';
  }

  /* ---------- 通用：地面透视网格 ---------- */
  function groundGrid(uid, y0, color, op) {
    return '<g stroke="' + color + '" stroke-width="1" opacity="' + (op || .13) + '">' +
      '<path d="M0 1080 L560 ' + y0 + '"/><path d="M300 1080 L720 ' + y0 + '"/>' +
      '<path d="M680 1080 L900 ' + y0 + '"/><path d="M1040 1080 L1060 ' + y0 + '"/>' +
      '<path d="M1400 1080 L1220 ' + y0 + '"/><path d="M1740 1080 L1380 ' + y0 + '"/>' +
      '<path d="M1920 1080 L1540 ' + y0 + '"/>' +
      '<path d="M0 ' + (y0 + 80) + ' L1920 ' + (y0 + 80) + '"/>' +
      '<path d="M0 ' + (y0 + 160) + ' L1920 ' + (y0 + 160) + '"/>' +
      '<path d="M0 ' + (y0 + 250) + ' L1920 ' + (y0 + 250) + '"/>' +
      '</g>';
  }

  /* ---------- 通用：士兵剪影 ---------- */
  function soldier(x, y, s, col, flip) {
    var t = flip ? ' transform="translate(' + (x * 2) + ',0) scale(-1,1)"' : '';
    return '<g' + t + ' opacity=".9">' +
      '<path d="M' + x + ' ' + y + ' L' + x + ' ' + (y - 34 * s) + ' C' + x + ' ' + (y - 46 * s) + ' ' + (x + 10 * s) + ' ' + (y - 54 * s) + ' ' + (x + 22 * s) + ' ' + (y - 54 * s) +
      ' C' + (x + 34 * s) + ' ' + (y - 54 * s) + ' ' + (x + 44 * s) + ' ' + (y - 46 * s) + ' ' + (x + 44 * s) + ' ' + (y - 34 * s) + ' L' + (x + 44 * s) + ' ' + y + ' Z" fill="' + col + '"/>' +
      '<path d="M' + (x + 22 * s) + ' ' + (y - 54 * s) + ' L' + (x + 22 * s) + ' ' + (y - 78 * s) + '" stroke="' + col + '" stroke-width="' + (3 * s) + '"/>' +
      '<path d="M' + (x + 22 * s) + ' ' + (y - 74 * s) + ' L' + (x + 48 * s) + ' ' + (y - 64 * s) + ' L' + (x + 22 * s) + ' ' + (y - 56 * s) + ' Z" fill="' + col + '"/>' +
      '<path d="M' + (x - 8 * s) + ' ' + y + ' L' + (x + 6 * s) + ' ' + (y - 60 * s) + ' L' + (x + 20 * s) + ' ' + y + ' Z" fill="' + col + '"/>' +
      '</g>';
  }

  /* ---------- 通用：火星粒子 ---------- */
  /* ---------- 通用：火焰舌（尖顶，可倾斜） ---------- */
  function flame(x, y, w, h, col, op, lean) {
    var hw = w / 2;
    var lx = (lean || 0);
    var tx = x + lx;
    return '<path d="M' + (x - hw) + ' ' + y +
      ' C' + (x - hw) + ' ' + (y - h * .22) +
      ' ' + (x - hw * .92) + ' ' + (y - h * .46) +
      ' ' + (x - hw * .50) + ' ' + (y - h * .66) +
      ' C' + (x - hw * .26) + ' ' + (y - h * .78) +
      ' ' + (x - hw * .12) + ' ' + (y - h * .88) +
      ' ' + (tx - hw * .04) + ' ' + (y - h * .97) +
      ' L' + tx + ' ' + (y - h) +
      ' C' + (tx + hw * .10) + ' ' + (y - h * .92) +
      ' ' + (x + hw * .30) + ' ' + (y - h * .82) +
      ' ' + (x + hw * .52) + ' ' + (y - h * .62) +
      ' C' + (x + hw * .82) + ' ' + (y - h * .42) +
      ' ' + (x + hw * .94) + ' ' + (y - h * .20) +
      ' ' + (x + hw) + ' ' + y + ' Z" fill="' + col + '" opacity="' + (op == null ? .85 : op) + '"/>';
  }

  /* ---------- 通用：火堆（多舌组合，高度错落） ---------- */
  function flameStack(x, y, w, h, outer, mid, core) {
    var hw = w / 2;
    return [
      flame(x - hw * .44, y, w * .46, h * .48, outer, .40, -hw * .14),
      flame(x + hw * .42, y, w * .42, h * .42, outer, .40, hw * .14),
      flame(x - hw * .14, y, w * .48, h * .68, outer, .44, -hw * .08),
      flame(x + hw * .12, y, w * .40, h * .58, outer, .42, hw * .06),
      flame(x - hw * .02, y, w * .56, h, outer, .34, 0),
      flame(x + hw * .02, y, w * .34, h * .64, mid || outer, .80, -hw * .05),
      flame(x - hw * .20, y, w * .22, h * .40, mid || outer, .70, -hw * .03),
      flame(x + hw * .04, y, w * .17, h * .34, core || '#fff2c0', .92, 0)
    ].join('');
  }

  /* ---------- 通用：烟柱（柔和） ---------- */
  function smoke(x, y, w, h, col, op) {
    return '<g opacity="' + (op || .35) + '" filter="url(#__smokeblur__)">' +
      '<ellipse cx="' + x + '" cy="' + (y - h * .18) + '" rx="' + (w * .5) + '" ry="' + (h * .22) + '" fill="' + col + '"/>' +
      '<ellipse cx="' + (x - w * .18) + '" cy="' + (y - h * .48) + '" rx="' + (w * .42) + '" ry="' + (h * .26) + '" fill="' + col + '"/>' +
      '<ellipse cx="' + (x + w * .14) + '" cy="' + (y - h * .76) + '" rx="' + (w * .34) + '" ry="' + (h * .24) + '" fill="' + col + '"/>' +
      '<ellipse cx="' + (x + w * .04) + '" cy="' + (y - h * .98) + '" rx="' + (w * .22) + '" ry="' + (h * .18) + '" fill="' + col + '"/>' +
      '</g>';
  }
  function embers(list, col) {
    return '<g fill="' + col + '">' + list.map(function (p) {
      return '<circle cx="' + p[0] + '" cy="' + p[1] + '" r="' + p[2] + '" opacity="' + p[3] + '"/>';
    }).join('') + '</g>';
  }

  /* ============================================================
     场景 1 · 虎牢关（黄昏攻城）
     ============================================================ */
  function hulao(uid) {
    var u = uid;
    return [
      '<defs>',
      '<linearGradient id="' + u + '-sky" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#0a1a26"/><stop offset=".32" stop-color="#14384a"/>',
        '<stop offset=".58" stop-color="#3d5a5e"/><stop offset=".74" stop-color="#8a6a4a"/>',
        '<stop offset="1" stop-color="#1a1410"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-sun" cx=".5" cy=".5" r=".5">',
        '<stop offset="0" stop-color="#ffd9a0" stop-opacity=".95"/>',
        '<stop offset=".35" stop-color="#ff9a4a" stop-opacity=".55"/>',
        '<stop offset="1" stop-color="#ff5a2a" stop-opacity="0"/>',
      '</radialGradient>',
      '<linearGradient id="' + u + '-mtn" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#1d3644"/><stop offset="1" stop-color="#0c1a24"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-mtn2" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#0e2029"/><stop offset="1" stop-color="#061017"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-wall" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#2a3038"/><stop offset=".55" stop-color="#161b21"/><stop offset="1" stop-color="#080b0e"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-grd" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#241d18"/><stop offset=".3" stop-color="#161210"/><stop offset="1" stop-color="#07060a"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-fog" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#6fa8c0" stop-opacity="0"/>',
        '<stop offset=".5" stop-color="#7fb8cc" stop-opacity=".18"/>',
        '<stop offset="1" stop-color="#8ac6d8" stop-opacity="0"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-beam" x1="0" y1="0" x2="1" y2="1">',
        '<stop offset="0" stop-color="#ffd9a0" stop-opacity=".26"/>',
        '<stop offset="1" stop-color="#ffd9a0" stop-opacity="0"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-vig" cx=".5" cy=".46" r=".62">',
        '<stop offset=".4" stop-color="#000" stop-opacity="0"/>',
        '<stop offset="1" stop-color="#000" stop-opacity=".82"/>',
      '</radialGradient>',
      '</defs>',

      '<rect width="1920" height="1080" fill="url(#' + u + '-sky)"/>',
      /* 星点 */
      '<g fill="#bfe8ff" opacity=".5">' +
        '<circle cx="220" cy="120" r="1.4"/><circle cx="410" cy="76" r="1"/>' +
        '<circle cx="640" cy="150" r="1.2"/><circle cx="880" cy="90" r="1"/>' +
        '<circle cx="1180" cy="130" r="1.3"/><circle cx="1420" cy="70" r="1"/>' +
        '<circle cx="1660" cy="150" r="1.2"/><circle cx="300" cy="210" r=".9"/>' +
        '<circle cx="1520" cy="210" r=".9"/></g>',
      /* 落日 */
      '<circle cx="1240" cy="470" r="300" fill="url(#' + u + '-sun)" opacity=".85"/>',
      '<circle cx="1240" cy="470" r="88" fill="#ffd08a" opacity=".55"/>',
      /* 薄雾横带 */
      '<g opacity=".15"><ellipse cx="700" cy="300" rx="560" ry="7" fill="#c8e2ee"/>' +
        '<ellipse cx="1520" cy="248" rx="440" ry="5" fill="#c8e2ee"/>' +
        '<ellipse cx="1150" cy="372" rx="660" ry="8" fill="#c8e2ee"/>' +
        '<ellipse cx="380" cy="200" rx="360" ry="5" fill="#c8e2ee"/></g>',
      '<g opacity=".09"><ellipse cx="900" cy="430" rx="700" ry="10" fill="#e8f4fa"/>' +
        '<ellipse cx="1600" cy="410" rx="480" ry="7" fill="#e8f4fa"/></g>',

      /* 远山 */
      '<path d="M0 560 L180 430 L320 520 L470 400 L640 540 L760 470 L900 570 L0 570 Z" fill="url(#' + u + '-mtn)" opacity=".85"/>',
      '<path d="M980 570 L1140 430 L1290 530 L1450 420 L1620 540 L1780 460 L1920 560 L1920 600 L980 600 Z" fill="url(#' + u + '-mtn)" opacity=".8"/>',
      '<path d="M0 640 L240 520 L400 610 L560 520 L720 640 L0 660 Z" fill="url(#' + u + '-mtn2)"/>',
      '<path d="M1240 660 L1420 540 L1580 630 L1740 550 L1920 660 L1920 700 L1240 700 Z" fill="url(#' + u + '-mtn2)"/>',

      /* 城墙 */
      '<path d="M960 620 L1920 620 L1920 792 L960 792 Z" fill="url(#' + u + '-wall)"/>',
      '<g stroke="#0a0f14" stroke-width="1.4" opacity=".55">' +
        '<path d="M960 648 L1920 648"/><path d="M960 676 L1920 676"/>' +
        '<path d="M960 704 L1920 704"/><path d="M960 732 L1920 732"/><path d="M960 760 L1920 760"/>' +
        '<path d="M1010 620 L1010 648"/><path d="M1090 648 L1090 676"/><path d="M1170 620 L1170 648"/>' +
        '<path d="M1250 676 L1250 704"/><path d="M1330 648 L1330 676"/><path d="M1410 704 L1410 732"/>' +
        '<path d="M1490 648 L1490 676"/><path d="M1570 620 L1570 648"/><path d="M1650 676 L1650 704"/>' +
        '<path d="M1730 648 L1730 676"/><path d="M1810 704 L1810 732"/><path d="M1870 620 L1870 648"/></g>',
      '<path d="M960 620 L1920 620" stroke="#5c7d96" stroke-width="2" opacity=".55"/>',
      '<path d="M960 620 L1920 620 L1920 700 L960 700 Z" fill="#8ab4cc" opacity=".07"/>',
      /* 垛口 */
      '<g fill="#1e2731">' +
        '<path d="M1000 592 L1050 592 L1050 620 L1000 620 Z"/>' +
        '<path d="M1080 592 L1130 592 L1130 620 L1080 620 Z"/>' +
        '<path d="M1160 592 L1210 592 L1210 620 L1160 620 Z"/>' +
        '<path d="M1560 592 L1610 592 L1610 620 L1560 620 Z"/>' +
        '<path d="M1640 592 L1690 592 L1690 620 L1640 620 Z"/>' +
        '<path d="M1720 592 L1770 592 L1770 620 L1720 620 Z"/>' +
        '<path d="M1800 592 L1850 592 L1850 620 L1800 620 Z"/>' +
        '<path d="M1870 592 L1910 592 L1910 620 L1870 620 Z"/></g>',
      /* 城门 */
      '<path d="M1300 792 L1300 668 C1300 640 1320 620 1352 620 C1384 620 1404 640 1404 668 L1404 792 Z" fill="#080b0e"/>',
      '<path d="M1314 792 L1314 672 C1314 652 1328 638 1352 638 C1376 638 1390 652 1390 672 L1390 792 Z" fill="#030507"/>',
      '<g fill="#3a2a18" opacity=".9">' +
        '<circle cx="1328" cy="700" r="3"/><circle cx="1352" cy="700" r="3"/><circle cx="1376" cy="700" r="3"/>' +
        '<circle cx="1328" cy="740" r="3"/><circle cx="1352" cy="740" r="3"/><circle cx="1376" cy="740" r="3"/></g>',
      /* 城楼 */
      '<path d="M1190 620 L1190 528 L1530 528 L1530 620 Z" fill="#1a2129"/>',
      '<path d="M1190 528 L1530 528 L1530 540 L1190 540 Z" fill="#2a3441"/>',
      '<g fill="#0e141a"><rect x="1206" y="540" width="12" height="80"/>' +
        '<rect x="1502" y="540" width="12" height="80"/><rect x="1352" y="540" width="12" height="80"/></g>',
      '<path d="M1166 528 L1554 528 L1508 486 L1212 486 Z" fill="#232c37"/>',
      '<path d="M1166 528 L1554 528" stroke="#4a5f74" stroke-width="2" opacity=".6"/>',
      '<path d="M1196 486 L1524 486 L1478 446 L1242 446 Z" fill="#2a3441"/>',
      '<path d="M1196 486 L1524 486" stroke="#556c84" stroke-width="2" opacity=".55"/>',
      '<path d="M1226 446 L1494 446 L1450 410 L1270 410 Z" fill="#313d4c"/>',
      '<path d="M1226 446 L1494 446" stroke="#61798f" stroke-width="1.8" opacity=".5"/>',
      '<path d="M1166 528 C1140 520 1118 506 1104 486 C1132 496 1150 510 1166 522 Z" fill="#2c3744"/>',
      '<path d="M1554 528 C1580 520 1602 506 1616 486 C1588 496 1570 510 1554 522 Z" fill="#2c3744"/>',
      '<path d="M1196 486 C1176 478 1160 466 1150 450 C1172 458 1186 470 1196 480 Z" fill="#333f4e"/>',
      '<path d="M1524 486 C1544 478 1560 466 1570 450 C1548 458 1534 470 1524 480 Z" fill="#333f4e"/>',
      /* 城楼窗 */
      '<g fill="#ff9a3a" opacity=".9"><rect x="1246" y="556" width="24" height="30"/>' +
        '<rect x="1448" y="556" width="24" height="30"/></g>',
      '<g fill="#ffb45a" opacity=".75"><rect x="1286" y="556" width="24" height="30"/>' +
        '<rect x="1408" y="556" width="24" height="30"/></g>',
      '<g fill="#ffd9a0" opacity=".55"><rect x="1246" y="556" width="24" height="10"/>' +
        '<rect x="1448" y="556" width="24" height="10"/></g>',
      '<g stroke="#0a0f14" stroke-width="2.5" fill="none">' +
        '<rect x="1246" y="556" width="24" height="30"/><rect x="1286" y="556" width="24" height="30"/>' +
        '<rect x="1408" y="556" width="24" height="30"/><rect x="1448" y="556" width="24" height="30"/></g>',
      /* 旗帜 */
      '<path d="M1240 410 L1240 330" stroke="#0e1318" stroke-width="4"/>',
      '<path d="M1240 336 L1312 352 L1240 374 Z" fill="#a81f2e"/>',
      '<path d="M1240 336 L1312 352" stroke="#e8413a" stroke-width="2" opacity=".8"/>',
      '<path d="M1480 410 L1480 336" stroke="#0e1318" stroke-width="4"/>',
      '<path d="M1480 342 L1418 358 L1480 380 Z" fill="#a81f2e"/>',
      /* 城墙火盆 */
      '<path d="M1120 620 L1130 620 L1128 596 L1122 596 Z" fill="#1b2128"/>',
      '<ellipse cx="1125" cy="588" rx="16" ry="20" fill="#ff8a3a" opacity=".85"/>',
      '<ellipse cx="1125" cy="590" rx="8" ry="12" fill="#ffd9a0"/>',
      '<path d="M1660 620 L1670 620 L1668 596 L1662 596 Z" fill="#1b2128"/>',
      '<ellipse cx="1665" cy="588" rx="16" ry="20" fill="#ff8a3a" opacity=".85"/>',
      '<ellipse cx="1665" cy="590" rx="8" ry="12" fill="#ffd9a0"/>',
      /* 城墙上守军 */
      soldier(1080, 620, .9, '#07090c'),
      soldier(1140, 620, .85, '#07090c'),
      soldier(1620, 620, .9, '#07090c', true),

      /* 地面 */
      '<path d="M0 700 L1920 700 L1920 1080 L0 1080 Z" fill="url(#' + u + '-grd)"/>',
      '<path d="M960 700 L1920 700 L1920 792 L900 792 Z" fill="#03050a" opacity=".55"/>',
      '<path d="M0 700 L1920 700" stroke="#4a7a8c" stroke-width="1.4" opacity=".30"/>',
      groundGrid(u, 700, '#3fe4ff', .12),

      /* 地面远景士兵 */
      soldier(756, 700, .8, '#07090c'),
      soldier(826, 700, .8, '#07090c'),
      soldier(996, 700, .8, '#07090c'),

      /* 旗帜 / 插地武器 */
      '<path d="M240 700 L246 830 L254 830 L260 700 Z" fill="#0c0f13"/>',
      '<path d="M254 706 L340 728 L254 756 Z" fill="#8f1a26"/>',
      '<path d="M254 706 L340 728" stroke="#e8413a" stroke-width="2" opacity=".7"/>',
      '<path d="M1660 700 L1666 826 L1674 826 L1680 700 Z" fill="#0c0f13"/>',
      '<path d="M1666 706 L1580 728 L1666 756 Z" fill="#8f1a26"/>',
      '<path d="M440 830 L446 736 L450 736 L456 830 Z" fill="#080a0d"/>',
      '<path d="M446 738 L436 706 L452 712 L462 700 L458 740 Z" fill="#0a0d11"/>',
      '<path d="M1470 862 L1476 780 L1480 780 L1486 862 Z" fill="#080a0d"/>',
      '<path d="M1476 782 L1466 754 L1482 760 L1492 748 L1488 784 Z" fill="#0a0d11"/>',

      /* 碎石 */
      '<g fill="#0d0f13" opacity=".8">' +
        '<ellipse cx="520" cy="820" rx="46" ry="9"/><ellipse cx="900" cy="900" rx="62" ry="11"/>' +
        '<ellipse cx="1420" cy="850" rx="52" ry="10"/><ellipse cx="300" cy="960" rx="70" ry="12"/>' +
        '<ellipse cx="1700" cy="940" rx="58" ry="10"/></g>',
      '<g fill="#6d1418" opacity=".35">' +
        '<ellipse cx="620" cy="880" rx="34" ry="6"/><ellipse cx="1180" cy="820" rx="26" ry="5"/>' +
        '<ellipse cx="1560" cy="980" rx="40" ry="7"/></g>',

      /* 近景栅栏 */
      '<g stroke="#0a0d11" stroke-width="6" opacity=".9">' +
        '<path d="M120 1080 L140 900"/><path d="M200 1080 L216 900"/><path d="M280 1080 L296 900"/>' +
        '<path d="M160 960 L300 940"/><path d="M170 1020 L310 1000"/>' +
        '<path d="M1720 1080 L1704 900"/><path d="M1800 1080 L1784 900"/>' +
        '<path d="M1740 960 L1660 940"/><path d="M1730 1020 L1650 1000"/></g>',

      /* 雾 / 光束 / 粒子 */
      '<rect x="0" y="560" width="1920" height="240" fill="url(#' + u + '-fog)"/>',
      '<path d="M1240 470 L1920 900 L1920 1080 L1600 1080 Z" fill="url(#' + u + '-beam)" opacity=".5"/>',
      embers([
        [700, 760, 2, .8], [860, 800, 1.4, .6], [1240, 740, 1.8, .7], [1380, 790, 1.2, .5],
        [560, 880, 1.6, .6], [1620, 860, 1.4, .55], [1020, 920, 2.2, .65], [1800, 780, 1.3, .5],
        [400, 820, 1.2, .45], [1120, 700, 1.6, .6]
      ], '#ff9a4a'),
      embers([[940, 960, 1.6, .5], [1520, 920, 1.2, .4], [260, 880, 1.4, .45], [1740, 1000, 1.3, .4]], '#3fe4ff'),
      vignette(u)
    ].join('');
  }

  /* ============================================================
     场景 2 · 血祭祭坛
     ============================================================ */
  function altar(uid) {
    var u = uid;
    return [
      '<defs>',
      '<linearGradient id="' + u + '-sky" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#0a0612"/><stop offset=".38" stop-color="#1c0f28"/>',
        '<stop offset=".68" stop-color="#3a1a44"/><stop offset="1" stop-color="#0a0510"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-glow" cx=".5" cy=".5" r=".5">',
        '<stop offset="0" stop-color="#d888ff" stop-opacity=".55"/>',
        '<stop offset=".4" stop-color="#a040c0" stop-opacity=".22"/>',
        '<stop offset="1" stop-color="#601080" stop-opacity="0"/>',
      '</radialGradient>',
      '<radialGradient id="' + u + '-vig" cx=".5" cy=".46" r=".62">',
        '<stop offset=".38" stop-color="#000" stop-opacity="0"/>',
        '<stop offset="1" stop-color="#000" stop-opacity=".86"/>',
      '</radialGradient>',
      '<linearGradient id="' + u + '-grd" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#1a0e24"/><stop offset="1" stop-color="#06030a"/>',
      '</linearGradient>',
      '</defs>',
      '<rect width="1920" height="1080" fill="url(#' + u + '-sky)"/>',
      '<circle cx="960" cy="470" r="520" fill="url(#' + u + '-glow)"/>',
      '<circle cx="960" cy="470" r="300" fill="url(#' + u + '-glow)" opacity=".7"/>',

      /* 远景山脊 */
      '<path d="M0 620 L200 500 L360 590 L540 490 L760 620 L960 540 L1180 620 L0 640 Z" fill="#140a1c" opacity=".9"/>',
      '<path d="M1100 640 L1320 520 L1500 610 L1700 530 L1920 640 L1920 680 L1100 680 Z" fill="#0e0614" opacity=".9"/>',

      /* 祭坛台基（多层圆台，收进画面内） */
      '<g opacity=".95">',
        '<ellipse cx="960" cy="900" rx="480" ry="70" fill="#140a1c"/>',
        '<ellipse cx="960" cy="892" rx="450" ry="64" fill="#1c1028"/>',
        '<ellipse cx="960" cy="878" rx="390" ry="55" fill="#241434"/>',
        '<ellipse cx="960" cy="866" rx="335" ry="46" fill="#2c1a3e"/>',
        '<ellipse cx="960" cy="854" rx="280" ry="38" fill="#362048"/>',
        '<ellipse cx="960" cy="844" rx="232" ry="31" fill="#402850"/>',
      '</g>',
      /* 台基发光边 */
      '<g stroke="#c060e0" fill="none" opacity=".5">',
        '<ellipse cx="960" cy="892" rx="450" ry="64"/>',
        '<ellipse cx="960" cy="866" rx="335" ry="46"/>',
        '<ellipse cx="960" cy="844" rx="232" ry="31"/>',
      '</g>',

      /* 中央祭台 */
      '<path d="M880 844 L880 736 L1040 736 L1040 844 Z" fill="#2a1838"/>',
      '<path d="M880 736 L1040 736 L1022 722 L898 722 Z" fill="#3a2248"/>',
      '<path d="M880 736 L1040 736" stroke="#e0a0ff" stroke-width="1.6" opacity=".55"/>',
      '<path d="M880 844 L1040 844" stroke="#c060e0" stroke-width="1.2" opacity=".4"/>',
      /* 祭台符文 */
      '<g stroke="#e0a0ff" fill="none" opacity=".65">',
        '<path d="M912 760 L1008 760"/><path d="M912 778 L1008 778"/>',
        '<circle cx="960" cy="806" r="16"/><circle cx="960" cy="806" r="7"/>',
        '<path d="M960 786 L960 826"/><path d="M940 806 L980 806"/>',
      '</g>',

      /* 四根石柱 */
      '<g>',
        '<path d="M430 866 L430 520 L474 520 L474 866 Z" fill="#1e1228"/>',
        '<path d="M430 520 L474 520 L474 534 L430 534 Z" fill="#2e1c3c"/>',
        '<path d="M422 534 L482 534 L482 550 L422 550 Z" fill="#3a2248"/>',
        '<path d="M1446 866 L1446 520 L1490 520 L1490 866 Z" fill="#1e1228"/>',
        '<path d="M1446 520 L1490 520 L1490 534 L1446 534 Z" fill="#2e1c3c"/>',
        '<path d="M1438 534 L1498 534 L1498 550 L1438 550 Z" fill="#3a2248"/>',
      '</g>',
      /* 柱上紫焰 */
      flameStack(452, 516, 70, 110, '#a040c0', '#c060e0', '#f0c0ff'),
      flameStack(1468, 516, 70, 110, '#a040c0', '#c060e0', '#f0c0ff'),

      /* 环形符文圈（收进画面） */
      '<g stroke="#c060e0" fill="none" opacity=".34">',
        '<circle cx="960" cy="600" r="228"/><circle cx="960" cy="600" r="176"/>',
        '<circle cx="960" cy="600" r="124"/>',
      '</g>',
      '<g stroke="#e0a0ff" fill="none" opacity=".24">',
        '<circle cx="960" cy="600" r="202" stroke-dasharray="6 14"/>',
        '<circle cx="960" cy="600" r="150" stroke-dasharray="4 10"/>',
      '</g>',

      /* 悬浮符文 */
      '<g fill="#e0a0ff" opacity=".8">' +
        '<circle cx="720" cy="330" r="2.6"/><circle cx="1200" cy="300" r="2.4"/>' +
        '<circle cx="1300" cy="560" r="2.2"/><circle cx="640" cy="590" r="2.4"/>' +
        '<circle cx="1080" cy="250" r="2"/><circle cx="830" cy="270" r="1.8"/>' +
        '<circle cx="1390" cy="430" r="2.2"/><circle cx="540" cy="460" r="1.8"/>' +
        '<circle cx="960" cy="380" r="2"/><circle cx="760" cy="620" r="1.6"/></g>',
      '<g fill="#ffd0ff" opacity=".55">' +
        '<circle cx="790" cy="460" r="1.4"/><circle cx="1150" cy="440" r="1.2"/>' +
        '<circle cx="900" cy="290" r="1.6"/><circle cx="1320" cy="660" r="1.2"/></g>',

      /* 地面 */
      '<path d="M0 900 L1920 900 L1920 1080 L0 1080 Z" fill="url(#' + u + '-grd)"/>',
      '<path d="M0 900 L1920 900" stroke="#c060e0" stroke-width="1.2" opacity=".25"/>',
      groundGrid(u, 900, '#c060e0', .08),

      /* 地面血纹 */
      '<g stroke="#a030c0" fill="none" opacity=".28">',
        '<path d="M300 990 C420 962 520 1000 640 980 S860 952 980 990"/>',
        '<path d="M960 1028 C1080 1000 1200 1038 1320 1010 S1520 980 1640 1018"/>',
      '</g>',
      embers([
        [420, 720, 2.2, .7], [1480, 700, 2, .6], [700, 880, 1.8, .55], [1250, 860, 2, .6],
        [900, 660, 1.6, .5], [1120, 740, 1.4, .45], [560, 950, 1.8, .5], [1600, 920, 1.6, .45]
      ], '#e0a0ff'),
      vignette(u)
    ].join('');
  }

  /* ============================================================
     场景 3 · 官渡营寨（夜袭）
     ============================================================ */
  function guandu(uid) {
    var u = uid;
    return [
      '<defs>',
      '<linearGradient id="' + u + '-sky" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#040c14"/><stop offset=".34" stop-color="#0a2030"/>',
        '<stop offset=".64" stop-color="#1a4050"/><stop offset="1" stop-color="#050c12"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-moon" cx=".5" cy=".5" r=".5">',
        '<stop offset="0" stop-color="#d8f4ff" stop-opacity=".85"/>',
        '<stop offset=".3" stop-color="#8dd8f0" stop-opacity=".28"/>',
        '<stop offset="1" stop-color="#3fa8c8" stop-opacity="0"/>',
      '</radialGradient>',
      '<linearGradient id="' + u + '-mtn" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#0a1c28"/><stop offset="1" stop-color="#040c14"/>',
      '</linearGradient>',
      '<linearGradient id="' + u + '-grd" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#0a1822"/><stop offset="1" stop-color="#03070c"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-vig" cx=".5" cy=".46" r=".62">',
        '<stop offset=".38" stop-color="#000" stop-opacity="0"/>',
        '<stop offset="1" stop-color="#000" stop-opacity=".86"/>',
      '</radialGradient>',
      '</defs>',
      '<rect width="1920" height="1080" fill="url(#' + u + '-sky)"/>',
      /* 月亮 */
      '<circle cx="1420" cy="240" r="240" fill="url(#' + u + '-moon)"/>',
      '<circle cx="1420" cy="240" r="62" fill="#e8f8ff" opacity=".75"/>',
      '<circle cx="1400" cy="226" r="14" fill="#c0e4f0" opacity=".5"/>',
      '<circle cx="1436" cy="256" r="9" fill="#c0e4f0" opacity=".45"/>',
      /* 星 */
      '<g fill="#dff2ff" opacity=".7">' +
        '<circle cx="240" cy="120" r="1.6"/><circle cx="420" cy="200" r="1.2"/>' +
        '<circle cx="620" cy="100" r="1.4"/><circle cx="860" cy="180" r="1.1"/>' +
        '<circle cx="1080" cy="90" r="1.5"/><circle cx="1680" cy="150" r="1.3"/>' +
        '<circle cx="1820" cy="280" r="1.1"/><circle cx="300" cy="320" r="1"/></g>',
      /* 薄云 */
      '<g opacity=".12"><ellipse cx="700" cy="300" rx="480" ry="8" fill="#a8d8ec"/>' +
        '<ellipse cx="1500" cy="400" rx="520" ry="9" fill="#a8d8ec"/></g>',

      /* 远山 */
      '<path d="M0 640 L200 520 L380 610 L560 500 L780 640 L0 660 Z" fill="url(#' + u + '-mtn)"/>',
      '<path d="M1080 660 L1280 530 L1480 620 L1680 520 L1920 660 L1920 700 L1080 700 Z" fill="url(#' + u + '-mtn)"/>',

      /* 营寨栅栏 */
      '<g stroke="#0a141c" stroke-width="9" opacity=".95">',
        '<path d="M0 760 L0 640"/><path d="M60 760 L60 640"/><path d="M120 760 L120 640"/>' +
        '<path d="M180 760 L180 640"/><path d="M240 760 L240 640"/><path d="M300 760 L300 640"/>',
        '<path d="M1620 760 L1620 640"/><path d="M1680 760 L1680 640"/><path d="M1740 760 L1740 640"/>' +
        '<path d="M1800 760 L1800 640"/><path d="M1860 760 L1860 640"/><path d="M1920 760 L1920 640"/>',
      '</g>',
      '<g stroke="#14222e" stroke-width="7">' +
        '<path d="M-10 690 L320 680"/><path d="M-10 730 L320 720"/>' +
        '<path d="M1600 690 L1930 680"/><path d="M1600 730 L1930 720"/></g>',

      /* 中景营帐（更矮、更亮、带受光面） */
      '<g>',
        /* 帐 A */
        '<path d="M400 760 L500 640 L600 760 Z" fill="#1e3a48"/>',
        '<path d="M500 640 L600 760 L500 760 Z" fill="#142a36"/>',
        '<path d="M500 640 L500 760" stroke="#3a6a80" stroke-width="1.6" opacity=".5"/>',
        '<path d="M455 760 L500 690 L545 760 Z" fill="#0a1820"/>',
        '<path d="M455 760 L500 690" stroke="#ffb45a" stroke-width="1.4" opacity=".4"/>',
        /* 帐 B */
        '<path d="M660 760 L760 646 L860 760 Z" fill="#1e3a48"/>',
        '<path d="M760 646 L860 760 L760 760 Z" fill="#142a36"/>',
        '<path d="M760 646 L760 760" stroke="#3a6a80" stroke-width="1.6" opacity=".5"/>',
        '<path d="M715 760 L760 696 L805 760 Z" fill="#0a1820"/>',
        /* 帐 C */
        '<path d="M1040 760 L1140 640 L1240 760 Z" fill="#1e3a48"/>',
        '<path d="M1140 640 L1240 760 L1140 760 Z" fill="#142a36"/>',
        '<path d="M1140 640 L1140 760" stroke="#3a6a80" stroke-width="1.6" opacity=".5"/>',
        '<path d="M1095 760 L1140 690 L1185 760 Z" fill="#0a1820"/>',
        /* 帐 D */
        '<path d="M1300 760 L1400 656 L1500 760 Z" fill="#1e3a48"/>',
        '<path d="M1400 656 L1500 760 L1400 760 Z" fill="#142a36"/>',
        '<path d="M1400 656 L1400 760" stroke="#3a6a80" stroke-width="1.6" opacity=".5"/>',
        '<path d="M1355 760 L1400 700 L1445 760 Z" fill="#0a1820"/>',
      '</g>',
      /* 帐顶尖旗 */
      '<g stroke="#1a2c38" stroke-width="2">' +
        '<path d="M500 640 L500 610"/><path d="M760 646 L760 616"/>' +
        '<path d="M1140 640 L1140 610"/><path d="M1400 656 L1400 626"/></g>',
      '<g fill="#a81f2e" opacity=".85">' +
        '<path d="M500 612 L520 620 L500 628 Z"/><path d="M1140 612 L1160 620 L1140 628 Z"/></g>',
      /* 帐篷灯火 */
      '<g fill="#ffb45a" opacity=".9">' +
        '<ellipse cx="500" cy="716" rx="9" ry="13"/><ellipse cx="760" cy="722" rx="8" ry="12"/>' +
        '<ellipse cx="1140" cy="716" rx="9" ry="13"/><ellipse cx="1400" cy="726" rx="8" ry="12"/></g>',
      '<g fill="#ffe8c0" opacity=".7">' +
        '<ellipse cx="500" cy="720" rx="4" ry="7"/><ellipse cx="1140" cy="720" rx="4" ry="7"/></g>',

      /* 望楼 */
      '<g>',
        '<path d="M700 620 L700 400 L740 400 L740 620 Z" fill="#0a1620"/>',
        '<path d="M680 400 L760 400 L740 380 L700 380 Z" fill="#16262f"/>',
        '<path d="M690 460 L750 460 L750 470 L690 470 Z" fill="#0e1c24"/>',
        '<path d="M700 380 L700 340" stroke="#0a1620" stroke-width="3"/>',
        '<path d="M700 344 L740 356 L700 368 Z" fill="#a81f2e"/>',
      '</g>',

      /* 地面 */
      '<path d="M0 760 L1920 760 L1920 1080 L0 1080 Z" fill="url(#' + u + '-grd)"/>',
      '<path d="M0 760 L1920 760" stroke="#3fa8c8" stroke-width="1.4" opacity=".28"/>',
      groundGrid(u, 760, '#3fe4ff', .12),

      /* 地面士兵 */
      soldier(340, 760, .95, '#050a10'),
      soldier(1080, 760, .9, '#050a10'),
      soldier(1540, 760, .95, '#050a10', true),

      /* 火把 */
      '<g>' +
        '<path d="M240 800 L246 720 L254 720 L260 800 Z" fill="#0a0d11"/>' +
        '<ellipse cx="250" cy="706" rx="16" ry="24" fill="#ff8a3a" opacity=".85"/>' +
        '<ellipse cx="250" cy="710" rx="8" ry="14" fill="#ffd9a0"/>' +
        '<path d="M1660 800 L1666 720 L1674 720 L1680 800 Z" fill="#0a0d11"/>' +
        '<ellipse cx="1670" cy="706" rx="16" ry="24" fill="#ff8a3a" opacity=".85"/>' +
        '<ellipse cx="1670" cy="710" rx="8" ry="14" fill="#ffd9a0"/>' +
      '</g>',

      /* 碎石 */
      '<g fill="#060c12" opacity=".85">' +
        '<ellipse cx="600" cy="880" rx="54" ry="10"/><ellipse cx="1100" cy="940" rx="70" ry="12"/>' +
        '<ellipse cx="1560" cy="860" rx="48" ry="9"/><ellipse cx="300" cy="1000" rx="64" ry="11"/></g>',

      embers([
        [300, 780, 1.6, .55], [900, 820, 1.4, .45], [1300, 800, 1.6, .5],
        [1600, 900, 1.3, .4], [700, 960, 1.8, .5], [1200, 1000, 1.5, .45]
      ], '#ff9a4a'),
      embers([[500, 700, 1.4, .5], [1450, 680, 1.2, .4], [1000, 760, 1.6, .45]], '#8df2ff'),
      vignette(u)
    ].join('');
  }

  /* ============================================================
     场景 4 · 洛阳焚城
     ============================================================ */
  function luoyang(uid) {
    var u = uid;
    return [
      '<defs>',
      '<linearGradient id="' + u + '-sky" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#1a0806"/><stop offset=".30" stop-color="#4a1a0c"/>',
        '<stop offset=".58" stop-color="#9a4418"/>',
        '<stop offset=".76" stop-color="#d07828"/><stop offset="1" stop-color="#2a0e06"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-fire" cx=".5" cy=".5" r=".5">',
        '<stop offset="0" stop-color="#ffd08a" stop-opacity=".9"/>',
        '<stop offset=".34" stop-color="#ff8a3a" stop-opacity=".45"/>',
        '<stop offset="1" stop-color="#c03010" stop-opacity="0"/>',
      '</radialGradient>',
      '<linearGradient id="' + u + '-grd" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="#2a1008"/><stop offset="1" stop-color="#080302"/>',
      '</linearGradient>',
      '<radialGradient id="' + u + '-vig" cx=".5" cy=".5" r=".62">',
        '<stop offset=".36" stop-color="#000" stop-opacity="0"/>',
        '<stop offset="1" stop-color="#000" stop-opacity=".84"/>',
      '</radialGradient>',
      '</defs>',
      '<rect width="1920" height="1080" fill="url(#' + u + '-sky)"/>',
      '<defs><filter id="__smokeblur__" x="-40%" y="-40%" width="180%" height="180%">' +
        '<feGaussianBlur stdDeviation="26"/></filter></defs>',
      '<circle cx="960" cy="600" r="620" fill="url(#' + u + '-fire)"/>',

      /* 烟柱 */
      smoke(340, 660, 260, 420, '#1a0a08', .42),
      smoke(980, 660, 320, 520, '#1a0a08', .48),
      smoke(1520, 660, 260, 440, '#1a0a08', .42),
      smoke(700, 620, 180, 320, '#2a1008', .30),
      smoke(1260, 620, 200, 340, '#2a1008', .30),

      /* 远处城墙剪影 */
      '<path d="M0 660 L1920 660 L1920 700 L0 700 Z" fill="#180806" opacity=".9"/>',
      '<g fill="#180806" opacity=".9">',
        '<path d="M120 660 L120 610 L160 610 L160 660 Z"/>',
        '<path d="M280 660 L280 600 L330 600 L330 660 Z"/>',
        '<path d="M1580 660 L1580 606 L1626 606 L1626 660 Z"/>',
        '<path d="M1740 660 L1740 616 L1780 616 L1780 660 Z"/>',
      '</g>',

      /* 燃烧的楼阁（主体） */
      '<g>',
        '<path d="M700 700 L700 560 L980 560 L980 700 Z" fill="#1e0a06"/>',
        '<path d="M676 560 L1004 560 L960 516 L720 516 Z" fill="#2a0e08"/>',
        '<path d="M712 516 L968 516 L924 476 L756 476 Z" fill="#321208"/>',
        '<path d="M676 560 C650 552 628 538 614 518 C642 528 660 542 676 554 Z" fill="#2a0e08"/>',
        '<path d="M1004 560 C1030 552 1052 538 1066 518 C1038 528 1020 542 1004 554 Z" fill="#2a0e08"/>',
        '<g fill="#ffb45a" opacity=".9"><rect x="740" y="590" width="26" height="36"/>' +
          '<rect x="800" y="590" width="26" height="36"/><rect x="860" y="590" width="26" height="36"/>' +
          '<rect x="920" y="590" width="26" height="36"/></g>',
        '<g stroke="#0a0302" stroke-width="2.5" fill="none">' +
          '<rect x="740" y="590" width="26" height="36"/><rect x="800" y="590" width="26" height="36"/>' +
          '<rect x="860" y="590" width="26" height="36"/><rect x="920" y="590" width="26" height="36"/></g>',
      '</g>',
      /* 楼阁火焰 */
      flameStack(716, 566, 210, 210, '#ff5a1a', '#ff9a3a', '#ffd9a0'),
      flameStack(846, 520, 250, 250, '#ff6a22', '#ffb45a', '#ffe8c0'),
      flameStack(962, 566, 200, 200, '#ff5a1a', '#ff9a3a', '#ffd9a0'),

      /* 侧翼燃烧塔 */
      '<g>',
        '<path d="M1400 700 L1400 600 L1560 600 L1560 700 Z" fill="#1e0a06"/>',
        '<path d="M1382 600 L1578 600 L1544 566 L1416 566 Z" fill="#2a0e08"/>',
        '<path d="M1416 566 L1544 566 L1512 538 L1448 538 Z" fill="#321208"/>',
        '<g fill="#ffb45a" opacity=".85"><rect x="1440" y="626" width="22" height="30"/>' +
          '<rect x="1500" y="626" width="22" height="30"/></g>',
      '</g>',
      flameStack(1408, 600, 90, 150, '#ff5a1a', '#ff9a3a', '#ffd9a0'),
      flameStack(1552, 600, 90, 150, '#ff5a1a', '#ff9a3a', '#ffd9a0'),
      flameStack(1480, 538, 80, 130, '#ff8a3a', '#ffc070', '#fff2c0'),

      /* 地面 */
      '<path d="M0 700 L1920 700 L1920 1080 L0 1080 Z" fill="url(#' + u + '-grd)"/>',
      '<path d="M0 700 L1920 700" stroke="#ff8a3a" stroke-width="1.6" opacity=".30"/>',
      groundGrid(u, 700, '#ffb45a', .10),

      /* 地面火焰 */
      '<g>',
        flameStack(250, 800, 100, 150, '#ff5a1a', '#ff9a3a', '#ffd9a0'),
        flameStack(1670, 820, 100, 150, '#ff5a1a', '#ff9a3a', '#ffd9a0'),
        flameStack(500, 880, 70, 110, '#ff6a22', '#ffb45a', '#ffe8c0'),
        flameStack(1450, 900, 70, 110, '#ff6a22', '#ffb45a', '#ffe8c0'),
        flameStack(120, 940, 60, 90, '#ff5a1a', '#ff9a3a', '#ffd9a0'),
        flameStack(1820, 960, 60, 90, '#ff5a1a', '#ff9a3a', '#ffd9a0'),
      '</g>',

      /* 地面余烬 */
      '<g fill="#2a0e06" opacity=".8">' +
        '<ellipse cx="600" cy="880" rx="58" ry="11"/><ellipse cx="1200" cy="940" rx="72" ry="13"/>' +
        '<ellipse cx="1600" cy="860" rx="50" ry="10"/></g>',

      /* 飘散火星（大量） */
      embers([
        [320, 620, 2.4, .85], [480, 540, 2, .7], [700, 460, 2.6, .8], [860, 400, 2, .65],
        [1020, 480, 2.4, .8], [1180, 380, 1.8, .6], [1340, 520, 2.2, .75], [1500, 440, 2, .7],
        [1640, 560, 2.4, .8], [1800, 480, 1.8, .6], [400, 760, 1.8, .55], [900, 820, 2, .6],
        [1300, 780, 1.8, .55], [1700, 860, 2, .6], [560, 900, 1.6, .5], [1120, 1000, 1.8, .5]
      ], '#ffb45a'),
      embers([
        [380, 660, 1.4, .5], [780, 500, 1.2, .4], [1260, 600, 1.4, .45],
        [1560, 700, 1.2, .4], [980, 900, 1.4, .45]
      ], '#ffe3a0'),
      vignette(u)
    ].join('');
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
