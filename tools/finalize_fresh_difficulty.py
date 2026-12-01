"""Finalize the developer fitter's output; never changes income or upgrade prices."""
import argparse
import json
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STAGES = ['city', 'earth', 'solar', 'outer', 'oort', 'neighborhood', 'galaxy', 'cluster', 'cosmos', 'brane']

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--input', type=Path, default=ROOT/'build/difficulty-candidate.json')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    data = json.loads(args.input.read_text(encoding='utf-8'))
    assert len(data['waves']) == len(data['boss']) == 10
    capped = 0
    for stage, name in enumerate(STAGES):
        row = data['waves'][stage]
        assert len(row) == 10 and all(math.isfinite(v) and v > 0 for v in row)
        assert math.isfinite(data['boss'][stage]) and data['boss'][stage] > 0
        if stage == 0:
            continue
        growth = float(re.search(r'^hp_growth=([0-9.]+)', (ROOT/f'data/{name}.tres').read_text(encoding='utf-8'), re.M)[1])
        for wave in range(10):
            row[wave] *= .85  # Headroom for seed and purchase-timing variation.
            if wave and row[wave]*growth > row[wave-1]*6:
                row[wave] = row[wave-1]*6/growth
                capped += 1
        data['boss'][stage] *= .85
    data['note'] = 'Fresh profile, no star-chart bonuses. Legal purchases and ultimates. Same-wave failed trials grant no carried income. 15% HP headroom; adjacent effective wave HP grows at most 6x. Income and upgrade prices unchanged.'
    data['calibration'] = {'seed':4262026, 'hp_headroom':.85, 'max_adjacent_hp_growth':6, 'profile':'fresh_no_meta_20261112'}
    args.output.write_text(json.dumps(data, ensure_ascii=False, indent=1)+'\n', encoding='utf-8')
    print(f'FINAL_DIFFICULTY stages=10 capped_waves={capped} output={args.output}')

if __name__ == '__main__':
    main()
