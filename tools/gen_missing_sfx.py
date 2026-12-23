# -*- coding: utf-8 -*-
"""生成缺失的音效 WAV。

代码里 SFX_NAMES 声明了 11 个键，但 assets/audio 下没有对应文件，播放会静默失败。
这里用合成方式补齐，保证每个键都有可用音效，避免运行时空指针式的静音。

每个音效都用可解释的合成方式：噪声 + 包络 + 滤波，参数按"这个动作应该听起来
像什么"来定，而不是随便生成。
"""
import math
import os
import random
import struct
import wave

SR = 44100
OUT = r'D:\DY\luanshi-fenghuo\assets\audio'


def write_wav(name, samples):
    """把 [-1,1] 的浮点样本写成 16-bit 单声道 WAV。"""
    path = os.path.join(OUT, name + '.wav')
    peak = max(1e-9, max(abs(s) for s in samples))
    # 归一化到 -1.5dB，避免削波同时保持音量一致
    gain = 0.84 / peak
    data = b''.join(
        struct.pack('<h', max(-32767, min(32767, int(s * gain * 32767))))
        for s in samples
    )
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    print('  %-16s %5.0fms' % (name, len(samples) / SR * 1000))


def env_ad(i, n, attack=0.01, decay=1.0, power=2.0):
    """attack/decay 包络。"""
    a = max(1, int(n * attack))
    if i < a:
        return i / a
    t = (i - a) / max(1, n - a)
    return max(0.0, (1.0 - t) ** power * decay)


def lowpass(samples, cutoff):
    """一阶低通，用来把噪声变闷。"""
    rc = 1.0 / (2 * math.pi * cutoff)
    dt = 1.0 / SR
    alpha = dt / (rc + dt)
    out = []
    prev = 0.0
    for s in samples:
        prev = prev + alpha * (s - prev)
        out.append(prev)
    return out


def highpass(samples, cutoff):
    rc = 1.0 / (2 * math.pi * cutoff)
    dt = 1.0 / SR
    alpha = rc / (rc + dt)
    out = []
    prev_in = 0.0
    prev_out = 0.0
    for s in samples:
        prev_out = alpha * (prev_out + s - prev_in)
        prev_in = s
        out.append(prev_out)
    return out


def tone(freq, dur, wave_type='sine', detune=0.0):
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        f = freq * (1.0 + detune * t)
        ph = 2 * math.pi * f * t
        if wave_type == 'sine':
            v = math.sin(ph)
        elif wave_type == 'square':
            v = 1.0 if math.sin(ph) > 0 else -1.0
        elif wave_type == 'saw':
            v = 2.0 * ((f * t) % 1.0) - 1.0
        else:
            v = math.sin(ph)
        out.append(v)
    return out


def noise(dur, seed=0):
    random.seed(seed)
    return [random.uniform(-1, 1) for _ in range(int(SR * dur))]


# --- talisman 符纸：短促的纸抖动 + 高频嘶声，像把符贴出去
def make_talisman():
    dur = 0.34
    n = int(SR * dur)
    hiss = highpass(noise(dur, 11), 2600)
    body = tone(880, dur, 'sine', -0.35)
    out = []
    for i in range(n):
        e = env_ad(i, n, 0.02, 1.0, 1.7)
        flutter = 1.0 + 0.35 * math.sin(2 * math.pi * 13 * i / SR)
        out.append((hiss[i] * 0.55 * flutter + body[i] * 0.45) * e)
    return out


# --- skill_cast 技能起手：上扬的魔法嗡鸣
def make_skill_cast():
    dur = 0.42
    n = int(SR * dur)
    base = tone(320, dur, 'saw', 0.55)
    shimmer = tone(640, dur, 'sine', 0.5)
    airy = lowpass(noise(dur, 21), 3200)
    out = []
    for i in range(n):
        e = env_ad(i, n, 0.12, 1.0, 1.4)
        out.append((base[i] * 0.42 + shimmer[i] * 0.30 + airy[i] * 0.28) * e)
    return out


# --- ultimate_cast 大招蓄力：更厚、更长、更低频，强调重量
def make_ultimate_cast():
    dur = 0.95
    n = int(SR * dur)
    low = tone(90, dur, 'saw', 0.9)
    mid = tone(180, dur, 'sine', 0.7)
    rumble = lowpass(noise(dur, 31), 420)
    out = []
    for i in range(n):
        # 前段渐强、后段释放
        t = i / n
        e = min(1.0, t / 0.55) * (1.0 if t < 0.72 else (1.0 - (t - 0.72) / 0.28))
        out.append((low[i] * 0.46 + mid[i] * 0.24 + rumble[i] * 0.30) * max(0.0, e))
    return out


# --- ui_denied 操作被拒：两下短促下行蜂鸣
def make_ui_denied():
    dur = 0.20
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        f = 420.0 if t < 0.09 else 300.0
        e = env_ad(i, n, 0.01, 1.0, 2.6)
        out.append(math.sin(2 * math.pi * f * t) * e)
    return out


# --- revive 复活：温暖上行，带一点希望的亮色
def make_revive():
    dur = 1.05
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        # 从 220Hz 滑到 660Hz，配三度叠音
        f = 220.0 + 440.0 * (t / dur)
        e = env_ad(i, n, 0.18, 1.0, 1.2)
        v = math.sin(2 * math.pi * f * t)
        v += 0.5 * math.sin(2 * math.pi * f * 1.25 * t)
        v += 0.25 * math.sin(2 * math.pi * f * 1.5 * t)
        out.append(v * e * 0.6)
    return out


# --- combo 连击提示：清脆的两声上行
def make_combo():
    dur = 0.22
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        f = 1320.0 if t < 0.08 else 1760.0
        e = env_ad(i, n, 0.005, 1.0, 3.0)
        out.append(math.sin(2 * math.pi * f * t) * e * 0.8)
    return out


# --- guard 格挡：金属撞击，短、亮、带余韵
def make_guard():
    dur = 0.30
    n = int(SR * dur)
    clang = [math.sin(2 * math.pi * f * i / SR) for i in range(n)
             for f in (0,)]  # placeholder replaced below
    out = []
    partials = (1180.0, 1720.0, 2410.0, 3300.0)
    for i in range(n):
        t = i / SR
        v = 0.0
        for k, f in enumerate(partials):
            v += math.sin(2 * math.pi * f * t) / (k + 1.6)
        e = env_ad(i, n, 0.004, 1.0, 3.2)
        out.append(v * e * 0.5)
    return out


# --- land 落地：闷响 + 低频冲击
def make_land():
    dur = 0.26
    n = int(SR * dur)
    thud = lowpass(noise(dur, 41), 260)
    sub = tone(72, dur, 'sine', -0.3)
    out = []
    for i in range(n):
        e = env_ad(i, n, 0.006, 1.0, 2.8)
        out.append((thud[i] * 0.62 + sub[i] * 0.5) * e)
    return out


# --- stagger 踉跄：不稳的抖动噪声
def make_stagger():
    dur = 0.36
    n = int(SR * dur)
    body = lowpass(noise(dur, 51), 900)
    out = []
    for i in range(n):
        e = env_ad(i, n, 0.03, 1.0, 1.9)
        wobble = 1.0 + 0.45 * math.sin(2 * math.pi * 7.5 * i / SR)
        out.append(body[i] * e * wobble)
    return out


# --- low_health 低血警告：两声心跳式闷击
def make_low_health():
    dur = 0.70
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        # 两次搏动：0ms 和 260ms
        v = 0.0
        for start in (0.0, 0.26):
            if t >= start:
                lt = t - start
                if lt < 0.16:
                    e = math.exp(-lt * 22.0)
                    v += math.sin(2 * math.pi * 58 * lt) * e
        out.append(v * 0.9)
    return out


# --- wave_clear 波次清空：明亮的上行三音
def make_wave_clear():
    dur = 0.85
    n = int(SR * dur)
    notes = (523.25, 659.25, 783.99)  # C5 E5 G5
    out = []
    for i in range(n):
        t = i / SR
        v = 0.0
        for k, f in enumerate(notes):
            start = k * 0.13
            if t >= start:
                lt = t - start
                e = math.exp(-lt * 4.2) * min(1.0, lt / 0.008)
                v += math.sin(2 * math.pi * f * lt) * e / (k + 1.4)
        out.append(v * 0.75)
    return out


BUILDERS = {
    'talisman': make_talisman,
    'skill_cast': make_skill_cast,
    'ultimate_cast': make_ultimate_cast,
    'ui_denied': make_ui_denied,
    'revive': make_revive,
    'combo': make_combo,
    'guard': make_guard,
    'land': make_land,
    'stagger': make_stagger,
    'low_health': make_low_health,
    'wave_clear': make_wave_clear,
}

if __name__ == '__main__':
    print('生成缺失音效 -> %s' % OUT)
    for name, builder in BUILDERS.items():
        write_wav(name, builder())
    print('done: %d files' % len(BUILDERS))
