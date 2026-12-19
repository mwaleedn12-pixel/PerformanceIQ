"""Create a read-only Android archive from a validated single-format ZIP."""
from collections import defaultdict, Counter
from pathlib import Path
import base64, gzip, json, sys, statistics, zipfile
from import_cricsheet import extract_match, player_key
from lines import summarize

def build(path):
    players={}
    history=defaultdict(list)
    games=[]
    with zipfile.ZipFile(path) as archive:
        for file in archive.namelist():
            if not file.endswith('.json'):
                continue
            data=json.loads(archive.read(file))
            info=data['info']
            if info['match_type']!='T20':
                raise ValueError("Only bundle T20 matches")
            mid=int(Path(file).stem)
            game=extract_match(mid,info,data)
            game.pop('full_data')
            game['blob']=base64.b64encode(gzip.compress(json.dumps(data,separators=(',',':')).encode(),mtime=0)).decode()
            game['lineups']=[name for names in info['players'].values() for name in names]
            game['lines']=summarize(data,mid,player_key)
            games.append(game)
            year=int(game['match_date'][:4])
            for team,names in info['players'].items():
                for name in names:
                    pid=player_key(name,info['registry']['people'])
                    p=players.setdefault(pid,dict(player_id=pid,name=name,teams=[],formats=['T20'],match_count=0,first_year=year,last_year=year))
                    if team not in p['teams']:
                        p['teams'].append(team)
                    p['match_count']+=1
                    p['first_year']=min(p['first_year'],year)
                    p['last_year']=max(p['last_year'],year)
            for r in game['lines']:
                history[r['player_id']].append((game['match_date'],mid,r))
    ranks=[]
    for pid,rows in history.items():
        totals=Counter()
        for _,_,r in rows:
            totals.update({k:v for k,v in r.items() if type(v)==int and k!='match_id'})
        scores=[r['runs'] for _,_,r in sorted(rows,reverse=True) if r['balls']]
        recent=[r['runs'] for _,_,r in sorted(rows,reverse=True)[:5] if r['balls']]
        t=totals
        ranks.append(dict(t,player_id=pid,name=players[pid]['name'],matches=len(rows),
            average=t['runs']/t['outs'] if t['outs'] else None,
            strike_rate=100*t['runs']/t['balls'] if t['balls'] else None,
            economy=6*t['conceded']/t['legal'] if t['legal'] else None,
            recent=statistics.mean(recent) if recent else None,
            consistency=100/(1+statistics.pstdev(scores)/statistics.mean(scores)) if len(scores)>=5 and sum(scores)>0 else None))
    result=dict(players=sorted(players.values(),key=lambda p:p['name']),
                matches=sorted(games,key=lambda m:(m['match_date'],m['match_id']),reverse=True),ranks=ranks)
    Path('assets/league.gz').write_bytes(gzip.compress(json.dumps(result,separators=(',',':')).encode(),mtime=0))
    print(len(players),'players',len(games),'matches',result['matches'][-1]['match_date'],result['matches'][0]['match_date'])
    print(players.get('8a75e999'))

if __name__=='__main__':
    build(sys.argv[1])
