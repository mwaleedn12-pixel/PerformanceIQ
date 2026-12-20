"""python tools/bundle.py build/people.csv build/world.zip [other.zip ...]"""
import csv, gzip, json, statistics, sys, zipfile
from collections import Counter, defaultdict
from pathlib import Path
from import_cricsheet import extract_match

NAMES = {
    'ba607b88':'Virat Kohli','740742ef':'Rohit Sharma','462411b3':'Jasprit Bumrah',
    'd2c2b2d5':'Sachin Tendulkar','30a45b23':'Steve Smith','dcce6f09':'David Warner',
    'd027ba9f':'Kane Williamson','a343262c':'Joe Root','e087956b':'Ben Stokes',
    'b681e71e':'Glenn Maxwell','12b610c2':'Travis Head','99b75528':'Jos Buttler',
    '3fb19989':'Mitchell Starc'
}
CREDIT = {'caught','caught and bowled','lbw','bowled','stumped','hit wicket'}
FIELDS = 'bat runs balls outs fours sixes high hundreds fifties bowl legal conceded wickets best cost four five catches stumpings runouts'.split()

def facts(data):
    totals = defaultdict(Counter)
    scores = []
    phases = defaultdict(lambda:[0]*6)
    for inn in data['innings']:
        if inn.get('super_over'):
            continue
        rows = defaultdict(Counter)
        score = sum(inn.get('penalty_runs',{}).values())
        lost = taken = 0
        for over in inn.get('overs',[]):
            for ball in over['deliveries']:
                a,b = ball['batter'],ball['bowler']
                bat,bowl = rows[a],rows[b]
                bat['bat']=bowl['bowl']=1
                if ball.get('non_striker'):
                    rows[ball['non_striker']]['bat']=1
                e,r = ball.get('extras',{}),ball['runs']
                score += r['total']
                n = r['batter']
                bat['runs'] += n
                bat['balls'] += 'wides' not in e
                if not r.get('non_boundary'):
                    bat['fours'] += n==4
                    bat['sixes'] += n==6
                bowl['legal'] += 'wides' not in e and 'noballs' not in e
                bowl['conceded'] += n+e.get('wides',0)+e.get('noballs',0)
                if data['info']['match_type']=='T20':
                    i = 0 if over['over']<6 else 2 if over['over']<15 else 4
                    phases[a][i]+=n
                    phases[a][i+1]+='wides' not in e
                for w in ball.get('wickets',[]):
                    k=w['kind']
                    if k not in ('retired hurt','retired not out','absent hurt'):
                        rows[w['player_out']]['outs']+=1
                        rows[w['player_out']]['bat']=1
                        lost+=1
                    if k in CREDIT:
                        bowl['wickets']+=1
                        taken+=1
                    if k=='caught and bowled':
                        bowl['catches']+=1
                    for f in w.get('fielders',[]):
                        key={'stumped':'stumpings','caught':'catches','run out':'runouts'}.get(k)
                        if key and f.get('name'):
                            rows[f['name']][key]+=1
        scores.append([inn['team'],score,lost,taken])
        for name,r in rows.items():
            t=totals[name]
            t.update(r)
            t['high']=max(t['high'],r['runs'])
            t['hundreds']+=r['runs']>=100
            t['fifties']+=50<=r['runs']<100
            t['four']+=r['wickets']==4
            t['five']+=r['wickets']>=5
            if r['bowl'] and ('best' not in t or (r['wickets'],-r['conceded'])>(t['best'],-t['cost'])):
                t['best'],t['cost']=r['wickets'],r['conceded']
    return scores,totals,phases

def encode(obj):
    return gzip.compress(json.dumps(obj,separators=(',',':')).encode(),compresslevel=3,mtime=0)

def team_leaders(history):
    teams=defaultdict(lambda:defaultdict(Counter))
    for pid,rows in history.items():
        for r in rows:
            teams[r[1]]['runs'][pid]+=r[3]
            teams[r[1]]['wickets'][pid]+=r[14]
    return {team:{metric:[(pid,value) for pid,value in counts.most_common(3) if value]
                  for metric,counts in metrics.items()} for team,metrics in teams.items()}

def build(register,*paths):
    with open(register,encoding='utf-8-sig') as f:
        names={r['identifier']:r for r in csv.DictReader(f)}
    games,players,history=[],{},defaultdict(list)
    seen=set()
    folder=Path('assets/cards')
    folder.mkdir(exist_ok=True)
    for path in paths:
        with zipfile.ZipFile(path) as archive:
            for file in archive.namelist():
                if not file.endswith('.json'):
                    continue
                source_id=Path(file).stem
                # WI-prefixed fixtures occupy a separate local integer namespace.
                mid=-int(source_id[3:]) if source_id.startswith('wi_') else int(source_id)
                if mid in seen:
                    continue
                seen.add(mid)
                data=json.loads(archive.read(file))
                info=data['info']
                g=extract_match(mid,info,data)
                for key in ('source_name','source_license','full_data'):
                    del g[key]
                intl=info.get('team_type')=='international'
                fmt=info['match_type']
                if intl and fmt=='T20':
                    fmt='T20I'
                g.update(source_id=source_id,international=intl,match_type=fmt)
                g['scores'],lines,phases=facts(data)
                year=int(g['match_date'][:4])
                g['ids']=[]
                for team,lineup in info['players'].items():
                    for name in lineup:
                        pid=info['registry']['people'][name]
                        if pid in g['ids']:
                            continue
                        g['ids'].append(pid)
                        reg=names.get(pid,{})
                        p=players.setdefault(pid,dict(player_id=pid,name=NAMES.get(pid,reg.get('unique_name',name)),aliases=[],teams=[],formats=[],match_count=0,first_year=year,last_year=year))
                        for alias in (name,reg.get('name')):
                            if alias and alias not in p['aliases']:
                                p['aliases'].append(alias)
                        if intl:
                            p.setdefault('country',team)
                        for k,v in [('teams',team),('formats',fmt)]:
                            if v not in p[k]:
                                p[k].append(v)
                        p['first_year']=min(p['first_year'],year)
                        p['last_year']=max(p['last_year'],year)
                        p['match_count']+=1
                        history[pid].append([mid,team,*[lines[name][k] for k in FIELDS],*phases[name]])
                part=len(games)//128
                blob=encode(data)
                with (folder/f'{part}.bin').open('wb' if len(games)%128==0 else 'ab') as out:
                    g['card']=[part,out.tell(),len(blob)]
                    out.write(blob)
                games.append(g)
                if len(games)%2000==0:
                    print(len(games),flush=True)
    games.sort(key=lambda g:(g['match_date'],g['match_id']),reverse=True)
    order={g['match_id']:i for i,g in enumerate(games)}
    boards=defaultdict(list)
    shards=defaultdict(dict)
    for pid,rows in history.items():
        rows.sort(key=lambda r:order[r[0]])
        shards[pid[:2]][pid]=rows
        by_format=defaultdict(list)
        for row in rows:
            by_format[games[order[row[0]]]['match_type']].append(row)
        for fmt,rows in [('All',rows),*by_format.items()]:
            t=dict(zip(FIELDS,map(sum,zip(*(r[2:] for r in rows)))))
            scores=[r[3] for r in rows if r[2]]
            boards[fmt].append(dict(player_id=pid,name=players[pid]['name'],matches=len(rows),
                **{k:t[k] for k in 'runs balls outs fours sixes legal conceded wickets catches'.split()},
                average=t['runs']/t['outs'] if t['outs'] else None,
                strike_rate=100*t['runs']/t['balls'] if t['balls'] else None,
                economy=6*t['conceded']/t['legal'] if t['legal'] else None,
                recent=statistics.mean(scores[:5]) if scores else None,scores=scores[:5],
                consistency=100/(1+statistics.pstdev(scores)/statistics.mean(scores)) if len(scores)>=5 and sum(scores)>0 else None))
    ranks=boards.pop('All')
    for fmt,board in boards.items():
        (folder/f'rank-{fmt}.gz').write_bytes(encode(dict(ranks=board)))
    for key,shard in shards.items():
        (folder/f'{key}.gz').write_bytes(encode(shard))
    summary=dict(players=len(players),matches=len(games),international=sum(g['international'] for g in games),
                 start=games[-1]['match_date'],end=games[0]['match_date'],formats=Counter(g['match_type'] for g in games),
                 events=Counter(g['event_name'] for g in games if g['event_name']),women=sum(g['gender']=='female' for g in games))
    Path('assets/league.gz').write_bytes(encode(dict(players=sorted(players.values(),key=lambda p:p['name']),matches=games,ranks=ranks,coverage=summary,leaders=team_leaders(history),fields=FIELDS)))
    Path('docs/coverage.json').write_text(json.dumps(summary,indent=2,sort_keys=True))
    print(len(games),len(players),players.get('ba607b88'))

if __name__=='__main__':
    build(*sys.argv[1:])
