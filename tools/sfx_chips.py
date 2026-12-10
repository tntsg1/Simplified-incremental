#!/usr/bin/env python3
"""The stake table's chip sounds (TODO 519): real coin recordings from the Sonniss GDC bundles, cut and levelled.

    python tools/sfx_chips.py

Writes assets/audio/sfx/chip_*.ogg and adds their keys to sfx_manifest.json (the count of variants each):
  chip_drop  (4)  a coin dropped on a wooden table and spinning out (Effectsworks - COINAGE, four takes)
  chip_clink (1)  coins dropped on coins (The Sound Pack Tree - Money)
  chip_stack (1)  a handful settling (CB Sound Design - Essential Sounds Vol.01 Coins)
  chip_push  (1)  a heavy fall of coins, the 全押 push (CB Sound Design)
  chip_lift  (1)  a few coins lifted, quiet (CB Sound Design)
Needs ffmpeg on PATH; the library lives outside the repository (G:/audio_library). Run Godot's --import after it.
"""
import json
import os
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = 'G:/audio_library/sonniss/files'
OUT = os.path.join(ROOT, 'assets', 'audio', 'sfx')
TABLE = LIB + '/Sonniss.com - GDC 2018 - Game Audio Bundle Part 3of8/Effectsworks - COINAGE/Coin_Wood_Table_Singles_Drop_Spin_Takes_5.wav'
CB = LIB + '/CB Sound Design - Essential Sounds Vol.01 Coins/'


def cut(src, dst, start=None, length=None, loud=-18.0, peak=-2.0):
    af = []
    if length is not None:
        af.append('afade=t=out:st=%.3f:d=0.12' % (length - 0.12))
    af += ['loudnorm=I=%.1f:TP=%.1f' % (loud, peak), 'aresample=44100']
    cmd = ['ffmpeg', '-y', '-loglevel', 'error']
    if start is not None:
        cmd += ['-ss', '%.3f' % start, '-t', '%.3f' % length]
    cmd += ['-i', src, '-af', ','.join(af), '-ac', '1', '-c:a', 'libvorbis', '-q:a', '5', os.path.join(OUT, dst)]
    subprocess.run(cmd, check=True)


def main():
    # the four takes of a coin on a wooden table (onsets found by silence: 0.41, 1.56, 2.95, 5.07 s)
    for i, (s, n) in enumerate([(.38, .6), (1.53, .7), (2.92, .6), (5.03, .6)]):
        cut(TABLE, 'chip_drop_%d.ogg' % i, s, n)
    cut(LIB + '/The Sound Pack Tree - Money/262703 - Drop Couple of Gold Coins on Coins 03.wav', 'chip_clink_0.ogg')
    cut(CB + 'many_coins_12.wav', 'chip_stack_0.ogg')
    cut(CB + 'falling_coins_rotation_1.wav', 'chip_push_0.ogg', loud=-16.0, peak=-1.5)
    cut(CB + 'handling_coins_7.wav', 'chip_lift_0.ogg', loud=-22.0, peak=-3.0)
    path = os.path.join(OUT, 'sfx_manifest.json')
    data = json.load(open(path, encoding='utf-8'))
    data.update({'chip_drop': 4, 'chip_clink': 1, 'chip_stack': 1, 'chip_push': 1, 'chip_lift': 1})
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(dict(sorted(data.items())), f, ensure_ascii=False, indent=1)
        f.write('\n')
    print('chip sounds written')


if __name__ == '__main__':
    main()
