/* ============================================================
   乱世烽火 · HERO KIT
   用配置对象生成统一风格的武将立绘 SVG
   所有角色共用同一套骨架 / 比例 / 光照逻辑
   ============================================================ */
(function (global) {
  'use strict';

  var VB = { w: 560, h: 940 };
  var _uid = 0;

  /* ---------- 骨架比例（viewBox 坐标） ---------- */
  var R = {
    groundY: 888,
    footY: 892,
    headTop: 92,
    headBot: 258,
    neckTop: 232,
    neckBot: 276,
    shoulderY: 232,
    waistY: 420,
    hipY: 470,
    kneeY: 660,
    cx: 280
  };

  function defs(c, uid) {
    return [
      '<defs>',
      '<linearGradient id="' + c.uid + '-g-robe" x1=".05" y1="0" x2=".95" y2="1">',
        '<stop offset="0" stop-color="' + c.robe[0] + '"/>',
        '<stop offset=".34" stop-color="' + c.robe[1] + '"/>',
        '<stop offset="1" stop-color="' + c.robe[2] + '"/>',
      '</linearGradient>',
      '<linearGradient id="' + c.uid + '-g-cape" x1=".35" y1="0" x2=".65" y2="1">',
        '<stop offset="0" stop-color="' + c.cape[0] + '"/>',
        '<stop offset=".5" stop-color="' + c.cape[1] + '"/>',
        '<stop offset="1" stop-color="' + c.cape[2] + '"/>',
      '</linearGradient>',
      '<linearGradient id="' + c.uid + '-g-plate" x1=".12" y1="0" x2=".88" y2="1">',
        '<stop offset="0" stop-color="' + c.plate[0] + '"/>',
        '<stop offset=".24" stop-color="' + c.plate[1] + '"/>',
        '<stop offset=".62" stop-color="' + c.plate[2] + '"/>',
        '<stop offset="1" stop-color="' + c.plate[3] + '"/>',
      '</linearGradient>',
      '<linearGradient id="' + c.uid + '-g-plate2" x1=".18" y1="0" x2=".82" y2="1">',
        '<stop offset="0" stop-color="' + c.plate2[0] + '"/>',
        '<stop offset=".48" stop-color="' + c.plate2[1] + '"/>',
        '<stop offset="1" stop-color="' + c.plate2[2] + '"/>',
      '</linearGradient>',
      '<linearGradient id="' + c.uid + '-g-accent" x1=".2" y1="0" x2=".8" y2="1">',
        '<stop offset="0" stop-color="' + c.accent[0] + '"/>',
        '<stop offset=".34" stop-color="' + c.accent[1] + '"/>',
        '<stop offset=".70" stop-color="' + c.accent[2] + '"/>',
        '<stop offset="1" stop-color="' + c.accent[3] + '"/>',
      '</linearGradient>',
      '<linearGradient id="' + c.uid + '-g-blade" x1=".08" y1="0" x2=".92" y2="1">',
        '<stop offset="0" stop-color="#ffffff"/>',
        '<stop offset=".20" stop-color="' + c.blade[0] + '"/>',
        '<stop offset=".48" stop-color="' + c.blade[1] + '"/>',
        '<stop offset=".80" stop-color="' + c.blade[2] + '"/>',
        '<stop offset="1" stop-color="' + c.blade[3] + '"/>',
      '</linearGradient>',
      '<linearGradient id="' + c.uid + '-g-skin" x1=".18" y1="0" x2=".82" y2="1">',
        '<stop offset="0" stop-color="' + c.skin[0] + '"/>',
        '<stop offset=".48" stop-color="' + c.skin[1] + '"/>',
        '<stop offset="1" stop-color="' + c.skin[2] + '"/>',
      '</linearGradient>',
      '<linearGradient id="' + c.uid + '-g-leg" x1=".1" y1="0" x2=".9" y2=".2">',
        '<stop offset="0" stop-color="' + c.leg[0] + '"/>',
        '<stop offset=".45" stop-color="' + c.leg[1] + '"/>',
        '<stop offset="1" stop-color="' + c.leg[2] + '"/>',
      '</linearGradient>',
      '<radialGradient id="' + c.uid + '-g-ground" cx=".5" cy=".5" r=".5">',
        '<stop offset="0" stop-color="' + c.glow + '" stop-opacity=".36"/>',
        '<stop offset=".5" stop-color="' + c.glow + '" stop-opacity=".13"/>',
        '<stop offset="1" stop-color="' + c.glow + '" stop-opacity="0"/>',
      '</radialGradient>',
      '<linearGradient id="' + c.uid + '-g-rim" x1="0" y1="0" x2="0" y2="1">',
        '<stop offset="0" stop-color="' + c.rim + '" stop-opacity=".95"/>',
        '<stop offset=".55" stop-color="' + c.rim + '" stop-opacity=".45"/>',
        '<stop offset="1" stop-color="' + c.rim + '" stop-opacity="0"/>',
      '</linearGradient>',
      '</defs>'
    ].join('');
  }

  /* ---------- 披风（收窄，不遮挡手臂） ---------- */
  function cape(c) {
    if (!c.hasCape) return '';
    return [
      '<path d="M228 262 C200 340 188 480 186 620 C184 726 192 812 206 866 L250 858 C238 800 232 704 236 604 C240 484 250 356 264 278 Z" fill="url(#' + c.uid + '-g-cape)"/>',
      '<path d="M332 262 C360 340 372 480 374 620 C376 726 368 812 354 866 L310 858 C322 800 328 704 324 604 C320 484 310 356 296 278 Z" fill="url(#' + c.uid + '-g-cape)"/>',
      '<g stroke="' + c.capeEdge + '" stroke-width="1.2" opacity=".34">',
        '<path d="M228 262 C200 340 188 480 186 620 C184 726 192 812 206 866"/>',
        '<path d="M332 262 C360 340 372 480 374 620 C376 726 368 812 354 866"/>',
      '</g>',
      '<g stroke="' + c.capeDark + '" stroke-width="1.8" opacity=".55">',
        '<path d="M208 400 C198 520 196 664 204 792"/>',
        '<path d="M352 400 C362 520 364 664 356 792"/>',
      '</g>'
    ].join('');
  }

  /* ---------- 腿 / 靴 ---------- */
  function legs(c) {
    var boot = c.boot;
    return [
      /* 左腿 */
      '<path d="M216 486 L274 486 L266 712 L220 712 Z" fill="url(#' + c.uid + '-g-leg)"/>',
      '<path d="M220 712 L266 712 L261 848 L226 848 Z" fill="' + c.legDark + '"/>',
      /* 右腿 */
      '<path d="M294 486 L352 486 L344 712 L298 712 Z" fill="url(#' + c.uid + '-g-leg)"/>',
      '<path d="M298 712 L344 712 L339 848 L304 848 Z" fill="' + c.legDark2 + '"/>',
      /* 护膝 */
      '<path d="M214 656 L272 656 L270 714 L218 714 Z" fill="url(#' + c.uid + '-g-plate2)"/>',
      '<path d="M296 656 L352 656 L348 714 L298 714 Z" fill="url(#' + c.uid + '-g-plate2)"/>',
      '<path d="M218 662 L268 662" stroke="' + c.hi + '" stroke-width="1.6" opacity=".52"/>',
      '<path d="M300 662 L346 662" stroke="' + c.hi + '" stroke-width="1.2" opacity=".30"/>',
      '<circle cx="243" cy="686" r="4.2" fill="url(#' + c.uid + '-g-accent)"/>',
      '<circle cx="323" cy="686" r="4.2" fill="url(#' + c.uid + '-g-accent)" opacity=".65"/>',
      /* 战靴 */
      '<path d="M218 842 L266 842 L268 872 C268 880 262 886 252 886 L212 886 C204 886 200 880 202 872 Z" fill="' + boot + '"/>',
      '<path d="M298 842 L346 842 L348 872 C348 880 342 886 332 886 L292 886 C284 886 280 880 282 872 Z" fill="' + boot + '"/>',
      '<path d="M204 878 L268 878 L270 886 L202 886 Z" fill="' + c.glow + '" opacity=".38"/>',
      '<path d="M282 878 L348 878 L350 886 L280 886 Z" fill="' + c.glow + '" opacity=".26"/>',
      '<path d="M226 846 L262 846" stroke="' + c.hi + '" stroke-width="1.3" opacity=".32"/>'
    ].join('');
  }

  /* ---------- 战裙 / 下摆 ---------- */
  function skirt(c) {
    var s = c.skirtStyle || 'armor';
    if (s === 'robe') {
      return [
        '<path d="M206 452 L354 452 L376 596 L184 596 Z" fill="url(#' + c.uid + '-g-robe)"/>',
        '<path d="M206 452 L354 452 L356 470 L204 470 Z" fill="url(#' + c.uid + '-g-accent)" opacity=".62"/>',
        '<g stroke="' + c.lineDark + '" stroke-width="1.6" opacity=".45">',
          '<path d="M232 470 L224 596"/><path d="M280 470 L280 596"/><path d="M328 470 L336 596"/>',
        '</g>'
      ].join('');
    }
    return [
      '<path d="M210 452 L350 452 L366 566 L194 566 Z" fill="url(#' + c.uid + '-g-robe)"/>',
      '<path d="M210 452 L350 452 L352 470 L208 470 Z" fill="url(#' + c.uid + '-g-accent)" opacity=".68"/>',
      '<g stroke="' + c.lineDark + '" stroke-width="2" opacity=".55">',
        '<path d="M236 470 L231 566"/><path d="M280 470 L280 566"/><path d="M324 470 L329 566"/>',
      '</g>',
      '<path d="M194 566 L366 566 L370 580 L190 580 Z" fill="' + c.lineDark + '" opacity=".75"/>',
      '<path d="M194 566 L366 566" stroke="' + c.glow + '" stroke-width="1" opacity=".25"/>'
    ].join('');
  }

  /* ---------- 躯干 ---------- */
  function torso(c) {
    return [
      '<path d="M172 268 C172 246 190 230 214 228 L346 228 C370 230 388 246 388 268 L378 372 L350 458 L210 458 L182 372 Z" fill="url(#' + c.uid + '-g-robe)"/>',
      '<path d="M188 270 C188 254 202 242 222 240 L338 240 C358 242 372 254 372 270 L362 356 L342 414 L218 414 L198 356 Z" fill="url(#' + c.uid + '-g-plate)"/>',
      '<g stroke="' + c.plateLine + '" stroke-width="1" opacity=".40">',
        '<path d="M208 274 L352 274"/><path d="M202 308 L358 308"/>',
        '<path d="M198 342 L362 342"/><path d="M280 240 L280 414"/>',
      '</g>',
      '<path d="M202 262 C210 250 224 244 240 244 L236 302 C220 304 208 298 202 284 Z" fill="' + c.hi + '" opacity=".14"/>',
      '<path d="M358 262 C350 250 336 244 320 244 L324 302 C340 304 352 298 358 284 Z" fill="' + c.shade + '" opacity=".42"/>'
    ].join('');
  }

  /* ---------- 护心镜 ---------- */
  function medallion(c) {
    if (c.hasMedallion === false) return '';
    return [
      '<path d="M263 294 C273 282 287 282 297 294 C305 304 301 322 287 330 L280 335 L273 330 C259 322 255 304 263 294 Z" fill="url(#' + c.uid + '-g-accent)"/>',
      '<circle cx="280" cy="306" r="6.2" fill="' + c.accentDark + '"/>',
      '<circle cx="280" cy="306" r="2.5" fill="' + c.accentHi + '"/>'
    ].join('');
  }

  /* ---------- 腰封 ---------- */
  function belt(c) {
    return [
      '<path d="M200 416 L360 416 L356 464 L204 464 Z" fill="url(#' + c.uid + '-g-accent)"/>',
      '<path d="M200 416 L360 416 L359 427 L201 427 Z" fill="' + c.accentHi + '" opacity=".72"/>',
      '<path d="M266 427 L294 427 L291 464 L269 464 Z" fill="url(#' + c.uid + '-g-plate2)"/>',
      '<path d="M266 440 L294 440" stroke="' + c.accentDark + '" stroke-width="1.4" opacity=".7"/>'
    ].join('');
  }

  /* ---------- 肩甲 ---------- */
  function shoulders(c) {
    var sp = c.spikes ? [
      '<path d="M158 246 L142 214 L172 236 Z" fill="url(#' + c.uid + '-g-plate2)"/>',
      '<path d="M402 246 L418 214 L388 236 Z" fill="url(#' + c.uid + '-g-plate2)"/>'
    ].join('') : '';
    return sp + [
      '<path d="M156 276 C156 246 178 228 210 228 L216 296 C186 312 160 300 156 282 Z" fill="url(#' + c.uid + '-g-plate2)"/>',
      '<path d="M404 276 C404 246 382 228 350 228 L344 296 C374 312 400 300 404 282 Z" fill="url(#' + c.uid + '-g-plate2)"/>',
      '<path d="M150 300 C156 322 184 334 216 320 L212 350 C182 360 154 346 148 320 Z" fill="' + c.plate2[2] + '"/>',
      '<path d="M410 300 C404 322 376 334 344 320 L348 350 C378 360 406 346 412 320 Z" fill="' + c.plate2[2] + '"/>',
      '<path d="M162 278 C168 256 186 242 210 240" stroke="' + c.hi + '" stroke-width="1.8" opacity=".60"/>',
      '<path d="M398 278 C392 256 374 242 350 240" stroke="' + c.hi + '" stroke-width="1.1" opacity=".26"/>',
      '<path d="M158 306 C170 320 190 326 210 318" stroke="' + c.glow + '" stroke-width="1.4" opacity=".46"/>'
    ].join('');
  }

  /* ---------- 手臂 ---------- */
  function arms(c) {
    return [
      '<path d="M164 302 L216 314 L206 424 L154 412 Z" fill="url(#' + c.uid + '-g-robe)"/>',
      '<path d="M154 412 L206 424 L198 512 L148 500 Z" fill="url(#' + c.uid + '-g-plate2)"/>',
      '<path d="M148 500 L198 512 L196 540 L146 526 Z" fill="' + c.plate2[2] + '"/>',
      '<path d="M158 418 L200 428" stroke="' + c.hi + '" stroke-width="1.4" opacity=".34"/>',
      '<path d="M396 302 L344 314 L354 424 L406 412 Z" fill="url(#' + c.uid + '-g-robe)"/>',
      '<path d="M406 412 L354 424 L362 512 L412 500 Z" fill="url(#' + c.uid + '-g-plate2)"/>',
      '<path d="M412 500 L362 512 L364 540 L414 526 Z" fill="' + c.plate2[2] + '"/>',
      '<path d="M360 418 L402 428" stroke="' + c.hi + '" stroke-width="1" opacity=".20"/>'
    ].join('');
  }

  /* ---------- 手 ---------- */
  function hands(c) {
    return [
      '<path d="M132 526 C132 514 140 508 150 510 L178 516 C188 518 192 525 192 534 L192 554 C192 566 184 572 174 570 L144 562 C135 560 130 553 130 544 Z" fill="url(#' + c.uid + '-g-skin)"/>',
      '<path d="M140 522 L186 534" stroke="' + c.skin[2] + '" stroke-width="1.4" opacity=".5"/>',
      '<path d="M138 536 L188 548" stroke="' + c.skin[2] + '" stroke-width="1.2" opacity=".38"/>',
      '<path d="M416 526 C416 514 408 508 398 510 L372 516 C362 518 358 525 358 534 L358 556 C358 568 366 574 376 572 L404 564 C413 562 418 555 418 546 Z" fill="url(#' + c.uid + '-g-skin)"/>'
    ].join('');
  }

  /* ---------- 头 / 脸 ---------- */
  function head(c) {
    var beard = '';
    if (c.beard === 'long') {
      beard = [
        '<path d="M236 228 C232 290 244 350 280 398 C316 350 328 290 324 228 C312 260 248 260 236 228 Z" fill="' + c.hair + '"/>',
        '<path d="M250 242 C246 298 256 342 280 378 C304 342 314 298 310 242 C298 266 262 266 250 242 Z" fill="' + c.hair2 + '"/>',
        '<g stroke="' + c.hair3 + '" stroke-width="1.1" opacity=".42">',
          '<path d="M258 260 L254 322"/><path d="M271 264 L269 346"/>',
          '<path d="M280 266 L280 374"/>',
          '<path d="M289 264 L291 346"/><path d="M302 260 L306 322"/>',
        '</g>',
        '<path d="M246 220 C254 228 266 230 278 226" stroke="' + c.hair + '" stroke-width="4" stroke-linecap="round" fill="none"/>',
        '<path d="M314 220 C306 228 294 230 282 226" stroke="' + c.hair + '" stroke-width="4" stroke-linecap="round" fill="none"/>'
      ].join('');
    } else if (c.beard === 'short') {
      beard = [
        '<path d="M238 226 C236 262 244 292 280 316 C316 292 324 262 322 226 C310 250 250 250 238 226 Z" fill="' + c.hair + '"/>',
        '<path d="M246 218 C254 226 266 228 278 224" stroke="' + c.hair + '" stroke-width="4" stroke-linecap="round" fill="none"/>',
        '<path d="M314 218 C306 226 294 228 282 224" stroke="' + c.hair + '" stroke-width="4" stroke-linecap="round" fill="none"/>'
      ].join('');
    } else if (c.beard === 'goatee') {
      beard = [
        '<path d="M258 240 C256 272 264 296 280 312 C296 296 304 272 302 240 C294 258 266 258 258 240 Z" fill="' + c.hair + '"/>',
        '<path d="M248 218 C256 226 268 228 278 224" stroke="' + c.hair + '" stroke-width="3.4" stroke-linecap="round" fill="none"/>',
        '<path d="M312 218 C304 226 292 228 282 224" stroke="' + c.hair + '" stroke-width="3.4" stroke-linecap="round" fill="none"/>'
      ].join('');
    }

    var hairBack = '';
    if (c.hairStyle === 'long') {
      hairBack = [
        '<path d="M226 160 C222 210 220 250 226 286 L240 280 C234 248 236 208 240 168 Z" fill="' + c.hair + '"/>',
        '<path d="M334 160 C338 210 340 250 334 286 L320 280 C326 248 324 208 320 168 Z" fill="' + c.hair + '"/>'
      ].join('');
    }

    var headgear = '';
    var h = c.headgear;
    if (h === 'helmet') {
      headgear = [
        '<path d="M222 166 C222 114 246 90 280 90 C314 90 338 114 338 166 Z" fill="url(#' + c.uid + '-g-plate2)"/>',
        '<path d="M228 162 C228 118 250 98 280 98 C310 98 332 118 332 162 Z" fill="' + c.plate[1] + '" opacity=".48"/>',
        '<path d="M216 160 L344 160 L348 180 L212 180 Z" fill="' + c.plate[1] + '"/>',
        '<path d="M216 162 L344 162" stroke="' + c.hi + '" stroke-width="1.6" opacity=".64"/>',
        '<path d="M212 178 L348 178" stroke="' + c.lineDark + '" stroke-width="1.7" opacity=".85"/>',
        '<path d="M276 96 L284 96 L284 160 L276 160 Z" fill="url(#' + c.uid + '-g-accent)" opacity=".80"/>',
        '<path d="M264 96 L296 96 L290 72 L270 72 Z" fill="url(#' + c.uid + '-g-accent)"/>',
        '<circle cx="280" cy="68" r="8" fill="url(#' + c.uid + '-g-accent)"/>',
        c.plume ? '<path d="M276 62 C262 28 284 -2 322 8 C294 20 282 42 288 64 Z" fill="url(#' + c.uid + '-g-accent)"/>' : '',
        c.plume ? '<path d="M280 60 C270 34 284 12 308 14" stroke="' + c.accentHi + '" stroke-width="1.8" opacity=".58" fill="none"/>' : '',
        '<path d="M220 166 C218 198 222 222 232 238 L240 230 C232 214 228 192 230 166 Z" fill="' + c.plate2[2] + '"/>',
        '<path d="M340 166 C342 198 338 222 328 238 L320 230 C328 214 332 192 330 166 Z" fill="' + c.plate2[2] + '"/>'
      ].join('');
    } else if (h === 'crown') {
      headgear = [
        '<path d="M224 160 C224 112 248 90 280 90 C312 90 336 112 336 160 Z" fill="url(#' + c.uid + '-g-plate2)"/>',
        '<path d="M214 156 L346 156 L346 176 L214 176 Z" fill="url(#' + c.uid + '-g-accent)"/>',
        '<path d="M214 158 L346 158" stroke="' + c.accentHi + '" stroke-width="1.6" opacity=".7"/>',
        '<path d="M262 96 L280 58 L298 96 Z" fill="url(#' + c.uid + '-g-accent)"/>',
        '<circle cx="280" cy="56" r="7" fill="' + c.accentHi + '"/>',
        '<path d="M240 92 L256 62 L272 92 Z" fill="url(#' + c.uid + '-g-accent)" opacity=".8"/>',
        '<path d="M288 92 L304 62 L320 92 Z" fill="url(#' + c.uid + '-g-accent)" opacity=".8"/>'
      ].join('');
    } else if (h === 'hat') {
      headgear = [
        /* 纶巾：低矮方巾 + 前额束带 */
        '<path d="M226 150 C226 112 248 92 280 92 C312 92 334 112 334 150 Z" fill="url(#' + c.uid + '-g-robe)"/>',
        '<path d="M232 146 C232 116 250 100 280 100 C310 100 328 116 328 146 Z" fill="' + c.shade + '" opacity=".35"/>',
        '<path d="M222 148 L338 148 L342 168 L218 168 Z" fill="url(#' + c.uid + '-g-accent)"/>',
        '<path d="M222 150 L338 150" stroke="' + c.accentHi + '" stroke-width="1.5" opacity=".7"/>',
        /* 巾顶小结 */
        '<path d="M266 96 C266 78 294 78 294 96 Z" fill="url(#' + c.uid + '-g-accent)"/>',
        '<path d="M280 82 L280 62" stroke="url(#' + c.uid + '-g-accent)" stroke-width="2.6"/>',
        '<circle cx="280" cy="58" r="5" fill="' + c.accentHi + '"/>',
        /* 垂带 */
        '<path d="M226 166 C218 190 218 214 224 234 L236 230 C232 210 232 188 238 168 Z" fill="' + c.robe[1] + '"/>',
        '<path d="M334 166 C342 190 342 214 336 234 L324 230 C328 210 328 188 322 168 Z" fill="' + c.robe[1] + '"/>',
        /* 鬓发 */
        '<path d="M228 156 C224 186 226 210 232 226 L242 220 C236 204 234 182 236 158 Z" fill="' + c.hair + '"/>',
        '<path d="M332 156 C336 186 334 210 328 226 L318 220 C324 204 326 182 324 158 Z" fill="' + c.hair + '"/>'
      ].join('');
    } else if (h === 'hood') {
      headgear = [
        '<path d="M216 172 C216 108 244 84 280 84 C316 84 344 108 344 172 C344 196 338 214 330 226 L230 226 C222 214 216 196 216 172 Z" fill="url(#' + c.uid + '-g-robe)"/>',
        '<path d="M240 172 C240 132 256 114 280 114 C304 114 320 132 320 172 L320 200 L240 200 Z" fill="' + c.shade + '" opacity=".55"/>',
        '<path d="M216 172 C216 108 244 84 280 84" stroke="' + c.hi + '" stroke-width="1.8" opacity=".5" fill="none"/>'
      ].join('');
    }

    var faceShadow = c.hooded ? '' : '<path d="M280 114 C308 114 326 130 326 164 L323 212 C321 240 302 256 280 256 Z" fill="' + c.skin[2] + '" opacity=".16"/>';
    var eyeGlow = c.eyeGlow || '#8df2ff';

    return [
      hairBack,
      '<path d="M234 164 C234 130 252 114 280 114 C308 114 326 130 326 164 L323 212 C321 240 302 256 280 256 C258 256 239 240 237 212 Z" fill="url(#' + c.uid + '-g-skin)"/>',
      faceShadow,
      '<path d="M242 188 L264 182" stroke="' + c.brow + '" stroke-width="5.6" stroke-linecap="round"/>',
      '<path d="M318 188 L296 182" stroke="' + c.brow + '" stroke-width="5.6" stroke-linecap="round"/>',
      '<path d="M246 203 L264 205" stroke="' + c.eye + '" stroke-width="3.4" stroke-linecap="round"/>',
      '<path d="M314 203 L296 205" stroke="' + c.eye + '" stroke-width="3.4" stroke-linecap="round"/>',
      '<circle cx="254" cy="204" r="2.2" fill="' + eyeGlow + '"/>',
      '<circle cx="306" cy="204" r="2.2" fill="' + eyeGlow + '"/>',
      '<path d="M280 202 L275 224 L285 224" stroke="' + c.skin[2] + '" stroke-width="1.7" stroke-linecap="round" fill="none"/>',
      '<path d="M270 234 L290 234" stroke="' + c.mouth + '" stroke-width="2" stroke-linecap="round"/>',
      beard,
      headgear
    ].join('');
  }

  /* ---------- 脖子 ---------- */
  function neck(c) {
    return [
      '<path d="M252 232 L308 232 L308 274 L252 274 Z" fill="' + c.skin[1] + '"/>',
      '<path d="M252 232 L308 232 L308 248 L252 248 Z" fill="' + c.skin[2] + '"/>'
    ].join('');
  }

  /* ---------- 武器 ---------- */
  var WEAPONS = {
    /* 长柄大刀（偃月刀） */
    glaive: function (c) {
      return [
        '<g transform="translate(-26,-14)">',
        '<path d="M144 232 L164 232 L164 898 L144 898 Z" fill="' + c.wpnWood + '"/>',
        '<path d="M152 236 L156 894" stroke="' + c.wpnWood2 + '" stroke-width="2" opacity=".72"/>',
        '<g fill="url(#' + c.uid + '-g-accent)">',
          '<path d="M140 252 L168 252 L168 270 L140 270 Z"/>',
          '<path d="M140 706 L168 706 L168 724 L140 724 Z"/>',
          '<path d="M140 820 L168 820 L168 838 L140 838 Z"/>',
        '</g>',
        '<path d="M164 232 C164 232 160 142 170 94 C180 44 218 18 264 24 C226 58 202 108 204 158 C206 200 220 226 241 250 C212 272 176 262 164 232 Z" fill="url(#' + c.uid + '-g-blade)"/>',
        '<path d="M164 232 C164 232 160 142 170 94 C180 44 218 18 264 24" stroke="#ffffff" stroke-width="1.9" opacity=".92"/>',
        '<path d="M178 212 C194 166 196 112 182 74" stroke="' + c.blade[3] + '" stroke-width="1.5" opacity=".40"/>',
        '<path d="M214 80 C200 114 194 160 200 206" stroke="' + c.blade[3] + '" stroke-width="1.3" opacity=".28"/>',
        '<path d="M175 182 C190 162 198 138 189 116 C183 100 172 90 161 82" stroke="' + c.accent[1] + '" stroke-width="2.3" fill="none" opacity=".9"/>',
        '<circle cx="187" cy="114" r="3.4" fill="' + c.accentHi + '"/>',
        '<path d="M144 236 L164 236 L164 300 L144 300 Z" fill="#120c04"/>',
        '<g stroke="#5c4222" stroke-width="2" opacity=".85">',
          '<path d="M144 246 L164 254"/><path d="M144 262 L164 270"/><path d="M144 278 L164 286"/>',
        '</g>',
        '</g>'
      ].join('');
    },

    /* 长枪 */
    spear: function (c) {
      return [
        '<g transform="translate(-18,0)">',
        '<path d="M146 190 L162 190 L162 900 L146 900 Z" fill="' + c.wpnWood + '"/>',
        '<path d="M152 194 L156 896" stroke="' + c.wpnWood2 + '" stroke-width="1.8" opacity=".7"/>',
        '<g fill="url(#' + c.uid + '-g-accent)">',
          '<path d="M142 214 L166 214 L166 228 L142 228 Z"/>',
          '<path d="M142 720 L166 720 L166 734 L142 734 Z"/>',
        '</g>',
        '<path d="M154 190 L154 92 C154 72 148 56 138 44 C152 52 164 70 168 92 C172 70 184 52 198 44 C188 56 182 72 182 92 L182 190 Z" fill="url(#' + c.uid + '-g-blade)"/>',
        '<path d="M154 190 L154 92 C154 72 148 56 138 44" stroke="#ffffff" stroke-width="1.7" opacity=".85"/>',
        '<path d="M168 150 L168 96" stroke="' + c.blade[3] + '" stroke-width="1.4" opacity=".45"/>',
        '<path d="M152 196 L164 196 L164 216 L152 216 Z" fill="url(#' + c.uid + '-g-accent)"/>',
        '<path d="M158 190 L158 128" stroke="' + c.accentHi + '" stroke-width="1.4" opacity=".7"/>',
        '<path d="M150 222 C154 214 162 214 166 222 L166 244 L150 244 Z" fill="' + c.accent[1] + '" opacity=".85"/>',
        '</g>'
      ].join('');
    },

    /* 弓 */
    bow: function (c) {
      return [
        '<g transform="translate(18,0)">',
        '<path d="M416 200 C472 210 496 268 496 330 C496 392 472 450 416 460" stroke="url(#' + c.uid + '-g-accent)" stroke-width="7" fill="none"/>',
        '<path d="M416 200 L416 460" stroke="' + c.accent[3] + '" stroke-width="1.8" opacity=".8"/>',
        '<path d="M416 204 L416 456" stroke="' + c.hi + '" stroke-width="1" opacity=".45"/>',
        '<path d="M416 330 L470 330" stroke="' + c.blade[1] + '" stroke-width="3"/>',
        '<path d="M470 330 L490 330 L482 324 L490 330 L482 336 Z" fill="' + c.blade[0] + '"/>',
        '<path d="M424 218 L438 232" stroke="' + c.accentHi + '" stroke-width="2" opacity=".8"/>',
        '<path d="M424 442 L438 428" stroke="' + c.accentHi + '" stroke-width="2" opacity=".8"/>',
        '</g>'
      ].join('');
    },

    /* 羽扇 */
    fan: function (c) {
      return [
        '<g transform="translate(30,10)">',
        '<path d="M392 470 L440 300" stroke="' + c.wpnWood + '" stroke-width="6" stroke-linecap="round"/>',
        '<path d="M440 300 C420 250 430 196 470 170 C500 200 502 258 476 300 Z" fill="url(#' + c.uid + '-g-robe)" opacity=".92"/>',
        '<path d="M440 300 C420 250 430 196 470 170" stroke="' + c.hi + '" stroke-width="1.8" opacity=".6" fill="none"/>',
        '<g stroke="' + c.accent[1] + '" stroke-width="1.6" opacity=".7">',
          '<path d="M446 292 C436 254 442 212 468 186"/>',
          '<path d="M456 296 C450 256 456 212 476 190"/>',
        '</g>',
        '<circle cx="470" cy="170" r="5" fill="' + c.accentHi + '"/>',
        '</g>'
      ].join('');
    },

    /* 双戟 / 重刃 */
    halberd: function (c) {
      return [
        '<g transform="translate(-24,-10)">',
        '<path d="M148 250 L164 250 L164 898 L148 898 Z" fill="' + c.wpnWood + '"/>',
        '<path d="M154 254 L158 894" stroke="' + c.wpnWood2 + '" stroke-width="1.8" opacity=".7"/>',
        '<g fill="url(#' + c.uid + '-g-accent)">',
          '<path d="M142 274 L170 274 L170 290 L142 290 Z"/>',
          '<path d="M142 690 L170 690 L170 706 L142 706 Z"/>',
        '</g>',
        '<path d="M156 250 L156 170 C156 150 146 134 132 122 C150 130 162 150 164 172 C168 148 182 130 200 122 C186 134 176 150 176 170 L176 250 Z" fill="url(#' + c.uid + '-g-blade)"/>',
        '<path d="M156 250 L156 170 C156 150 146 134 132 122" stroke="#ffffff" stroke-width="1.7" opacity=".85"/>',
        '<path d="M166 200 L166 160" stroke="' + c.blade[3] + '" stroke-width="1.4" opacity=".4"/>',
        '<path d="M150 258 L172 258 L172 278 L150 278 Z" fill="' + c.accent[1] + '"/>',
        '<path d="M132 180 C120 190 116 206 122 220" stroke="' + c.accent[1] + '" stroke-width="2.4" fill="none" opacity=".85"/>',
        '</g>'
      ].join('');
    }
  };

  /* ---------- 边缘光 ---------- */
  function rimLight(c) {
    return [
      '<g stroke="url(#' + c.uid + '-g-rim)" stroke-width="2.4" fill="none" opacity=".62">',
        '<path d="M172 268 C172 246 190 230 214 228"/>',
        '<path d="M156 276 C156 246 178 228 210 228"/>',
        '<path d="M222 166 C222 114 246 90 280 90"/>',
        '<path d="M164 302 L216 314"/>',
        '<path d="M188 270 C188 254 202 242 222 240"/>',
      '</g>'
    ].join('');
  }

  /* ---------- 组装 ---------- */
  function render(c) {
    if (!c.uid) { c.uid = 'h' + (++_uid); }
    var parts = [];
    parts.push('<svg viewBox="0 0 ' + VB.w + ' ' + VB.h + '" fill="none" xmlns="http://www.w3.org/2000/svg">');
    parts.push(defs(c));
    parts.push('<ellipse cx="280" cy="888" rx="252" ry="46" fill="url(#' + c.uid + '-g-ground)"/>');
    parts.push(cape(c));
    parts.push(legs(c));
    parts.push(skirt(c));
    parts.push(torso(c));
    parts.push(medallion(c));
    parts.push(belt(c));
    parts.push(shoulders(c));
    parts.push(arms(c));
    if (WEAPONS[c.weapon]) parts.push(WEAPONS[c.weapon](c));
    parts.push(hands(c));
    parts.push(neck(c));
    parts.push(head(c));
    parts.push(rimLight(c));
    parts.push('</svg>');
    return parts.join('');
  }

  global.HeroKit = { render: render, R: R };
})(window);
