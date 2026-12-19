"""Per-match player facts for the ranking RPC."""
from collections import Counter

def summarize(data, match_id, key):
    info = data["info"]
    people = info.get("registry", {}).get("people", {})
    stats = {name: Counter() for names in info["players"].values() for name in names}
    for innings in data.get("innings", []):
        if innings.get("super_over"):
            continue
        for over in innings.get("overs", []):
            for ball in over["deliveries"]:
                bat, bowl = stats[ball["batter"]], stats[ball["bowler"]]
                e, runs = ball.get("extras", {}), ball["runs"]
                n = runs["batter"]
                bat["runs"] += n
                bat["balls"] += int("wides" not in e)
                if not runs.get("non_boundary"):
                    bat["fours"] += int(n == 4)
                    bat["sixes"] += int(n == 6)
                bowl["legal"] += int("wides" not in e and "noballs" not in e)
                bowl["conceded"] += n + e.get("wides", 0) + e.get("noballs", 0)
                for wicket in ball.get("wickets", []):
                    kind = wicket["kind"]
                    if kind not in ("retired hurt", "absent hurt", "retired not out"):
                        stats[wicket["player_out"]]["outs"] += 1
                    if kind in ("caught", "caught and bowled", "stumped", "bowled", "lbw", "hit wicket"):
                        bowl["wickets"] += 1
                    if kind == "caught and bowled":
                        bowl["catches"] += 1
                    if kind == "caught":
                        for f in wicket.get("fielders", []):
                            if f.get("name") in stats:
                                stats[f["name"]]["catches"] += 1
    fields = "runs balls outs wickets legal conceded fours sixes catches".split()
    return [dict(match_id=match_id, player_id=key(name, people), team=team,
                 **{k: stats[name][k] for k in fields})
            for team, names in info["players"].items() for name in names]
