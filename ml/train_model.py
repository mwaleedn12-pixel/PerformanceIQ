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
            batting_teams = {}
            for innings in match.get('innings', []):
                if innings.get('super_over'):
                    continue
                for over in innings['overs']:
                    for ball in over['deliveries']:
                        if ball['batter'] in people:
                            pid = people[ball['batter']]
                            runs[pid] += ball['runs']['batter']
                            batting_teams[pid] = innings['team']
            for pid, score in runs.items():
                opposition = next((team for team in info['teams'] if team != batting_teams[pid]), None)
                yield day, mid, pid, info['match_type'], score, info.get('venue'), opposition

def mean(xs):
    return sum(xs)/len(xs)

def train(rows):
    histories = defaultdict(list)
    examples = []
    for day, by_day in groupby(sorted(rows), lambda r:r[0]):
        batch = list(by_day)
        for _, _, pid, fmt, y, venue, opposition in batch:
            history = histories[pid,fmt]
            if len(history) >= 5:
                examples.append((day, pid, fmt, mean(history[-5:]), y, venue, opposition))
        for _, _, pid, fmt, y, venue, opposition in batch:
            histories[pid,fmt].append(y)
    days = sorted({r[0] for r in examples})
    if len(days)<10:
        raise ValueError('Need at least ten eligible dates after warm-up')
    split = days[int(.8*len(days))]
    fit = [(pid,fmt,x,y,venue,opposition) for d,pid,fmt,x,y,venue,opposition in examples if d<split]
    test = [(pid,fmt,x,y,venue,opposition) for d,pid,fmt,x,y,venue,opposition in examples if d>=split]
    fit_x, fit_y = [(x,y) for _,_,x,y,_,_ in fit], [y for _,_,_,y,_,_ in fit]
    mx, my = map(mean, zip(*fit_x))
    variance = sum((x-mx)**2 for x,y in fit_x)
    slope = sum((x-mx)*(y-my) for x,y in fit_x)/variance if variance else 0
    intercept = my-slope*mx
    venue_residuals, opponent_residuals = defaultdict(list), defaultdict(list)
    for pid,fmt,x,y,venue,opposition in fit:
        residual = y - max(0,slope*x+intercept)
        if venue: venue_residuals[pid,fmt,venue].append(residual)
        if opposition: opponent_residuals[pid,fmt,opposition].append(residual)
    venue_effects = {'|'.join(k): mean(v)*0.5 for k,v in venue_residuals.items() if len(v)>=5}
    opponent_effects = {'|'.join(k): mean(v)*0.5 for k,v in opponent_residuals.items() if len(v)>=5}
    errors = [abs(y-max(0,slope*x+intercept)) for _,_,x,y,_,_ in test]
    context_errors = []
    for pid,fmt,x,y,venue,opposition in test:
        estimate = slope*x + intercept
        estimate += venue_effects.get(f'{pid}|{fmt}|{venue}', 0)
        estimate += opponent_effects.get(f'{pid}|{fmt}|{opposition}', 0)
        context_errors.append(abs(y - max(0, estimate)))
    return dict(slope=slope,intercept=intercept,mae=mean(errors),
                rmse=math.sqrt(mean([e*e for e in errors])),
                baseline_mae=mean([abs(y-my) for _,_,x,y,_,_ in test]),
                context_mae=mean(context_errors),
                train_size=len(fit),test_size=len(test),split=split,through=days[-1],
                trained=date.today().isoformat(),
                features={pid+'|'+fmt:mean(v[-5:]) for (pid,fmt),v in histories.items() if len(v)>=5},
                venue_effects=venue_effects, opponent_effects=opponent_effects)

if __name__=='__main__':
    model=train(observations(sys.argv[1]))
    print({k:v for k,v in model.items() if k not in ('features', 'venue_effects', 'opponent_effects')})
    Path('assets/models/forecast.json').write_text(json.dumps(model,allow_nan=False))
