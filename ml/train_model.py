"""Next batting appearance regression. Only strictly earlier dates enter features."""
from collections import defaultdict
from datetime import date
from itertools import groupby
import json
import math
from pathlib import Path
import sys
from zipfile import ZipFile

def observations(path):
    seen = set()
    with ZipFile(path) as archive:
        for f in archive.infolist():
            if not f.filename.endswith('.json'):
                continue
            mid = int(Path(f.filename).stem)
            if mid in seen or f.file_size > 16000000:
                raise ValueError('Duplicate or oversized match')
            seen.add(mid)
            match = json.loads(archive.read(f))
            info = match['info']
            day = date.fromisoformat(info['dates'][0]).isoformat()
            people = info.get('registry', {}).get('people', {})
            runs = defaultdict(int)
            for innings in match.get('innings', []):
                if innings.get('super_over'):
                    continue
                for over in innings['overs']:
                    for ball in over['deliveries']:
                        if ball['batter'] in people:
                            runs[people[ball['batter']]] += ball['runs']['batter']
            for pid, score in runs.items():
                yield day, mid, pid, info['match_type'], score

def mean(xs):
    return sum(xs)/len(xs)

def train(rows):
    histories = defaultdict(list)
    examples = []
    for day, by_day in groupby(sorted(rows), lambda r:r[0]):
        batch = list(by_day)
        for _, _, pid, fmt, y in batch:
            history = histories[pid,fmt]
            if len(history) >= 5:
                examples.append((day, mean(history[-5:]), y))
        for _, _, pid, fmt, y in batch:
            histories[pid,fmt].append(y)
    days = sorted({r[0] for r in examples})
    if len(days)<10:
        raise ValueError('Need at least ten eligible dates after warm-up')
    split = days[int(.8*len(days))]
    fit = [(x,y) for d,x,y in examples if d<split]
    test = [(x,y) for d,x,y in examples if d>=split]
    mx, my = map(mean, zip(*fit))
    variance = sum((x-mx)**2 for x,y in fit)
    slope = sum((x-mx)*(y-my) for x,y in fit)/variance if variance else 0
    intercept = my-slope*mx
    errors = [abs(y-max(0,slope*x+intercept)) for x,y in test]
    return dict(slope=slope,intercept=intercept,mae=mean(errors),
                rmse=math.sqrt(mean([e*e for e in errors])),
                baseline_mae=mean([abs(y-my) for x,y in test]),
                train_size=len(fit),test_size=len(test),split=split,through=days[-1],
                trained=date.today().isoformat(),
                features={pid+'|'+fmt:mean(v[-5:]) for (pid,fmt),v in histories.items() if len(v)>=5})

if __name__=='__main__':
    model=train(observations(sys.argv[1]))
    print({k:v for k,v in model.items() if k!='features'})
    Path('assets/models/forecast.json').write_text(json.dumps(model,allow_nan=False))
