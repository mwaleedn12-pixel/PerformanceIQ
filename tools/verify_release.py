"""Verify actual packaged scorecards, player histories, photos and coverage."""
import gzip
import hashlib
import json
from collections import Counter
from pathlib import Path
import zipfile

APK = Path("build/app/outputs/flutter-apk/app-release.apk")
PREFIX = "assets/flutter_assets/assets/"

def inspect(path):
    with zipfile.ZipFile(path) as apk:
        files = apk.namelist()
        assert not any(f.lower().endswith(".glb") or "model_viewer" in f for f in files)
        def asset(name):
            actual = apk.read(PREFIX + name)
            assert actual == (Path("assets") / name).read_bytes(), name
            return actual
        data = json.loads(gzip.decompress(asset("league.gz")))
        players = {p["player_id"]:p for p in data["players"]}
        games = {g["match_id"]:g for g in data["matches"]}
        assert len(games) == len(data["matches"])
        assert len(players) == len(data["players"])
        c = data["coverage"]
        assert c == json.loads(Path("docs/coverage.json").read_text())
        assert len(games) == c["matches"] and len(players) == c["players"]
        assert Counter(g["match_type"] for g in games.values()) == c["formats"]
        assert Counter(g["event_name"] for g in games.values() if g["event_name"]) == c["events"]
        assert sum(g["international"] for g in games.values()) == c["international"]
        photos = json.loads(asset("images/players/registry.json"))
        for p in photos:
            assert players[p["player_id"]]["name"] == p["display_name"]
            asset(p["portrait_url"].removeprefix("assets/"))
        for fmt in c["formats"]:
            asset(f"cards/rank-{fmt}.gz")
        stats = {p["player_id"]:p for p in data["ranks"]}
        checked = set()
        for shard in sorted({pid[:2] for pid in players}):
            rows = json.loads(gzip.decompress(asset(f"cards/{shard}.gz")))
            for pid, history in rows.items():
                assert len(history) == len({r[0] for r in history}) == players[pid]["match_count"]
                assert all(pid in games[r[0]]["ids"] for r in history)
                assert sum(r[3] for r in history) == stats[pid]["runs"]
                assert sum(r[14] for r in history) == stats[pid]["wickets"]
                checked.add(pid)
        assert checked == set(players)
        last = None
        for g in sorted(games.values(),key=lambda g:g["card"]):
            part,start,size = g["card"]
            if last != part:
                blob = asset(f"cards/{part}.bin")
                last = part
            raw = gzip.decompress(blob[start:start+size])
            assert raw.startswith(b'{') and g["match_date"].encode() in raw
        details = {}
        for pid,event in [("ba607b88","Indian Premier League"),("8a75e999","Pakistan Super League")]:
            p = players[pid]
            matches = [g for g in games.values() if pid in g["ids"]]
            assert any(g["event_name"]==event for g in matches)
            assert any(g["international"] for g in matches)
            details[p["name"]] = dict(id=pid, aliases=p["aliases"], formats=dict(Counter(g["match_type"] for g in matches)), league=sum(g["event_name"]==event for g in matches))
        with path.open("rb") as stream:
            digest = hashlib.file_digest(stream,"sha256").hexdigest()
        return dict(sha256=digest, bytes=path.stat().st_size,
                    players=len(players),matches=len(games),events=len(c["events"]),international=c["international"],
                    IPL=c["events"]["Indian Premier League"],PSL=c["events"]["Pakistan Super League"],
                    formats=c["formats"],women=c["women"],start=c["start"],end=c["end"],profiles=details,portraits=len(photos),glb=0)

if __name__ == "__main__":
    report = json.dumps(inspect(APK),indent=2)
    Path("docs/release-verification.json").write_text(report+"\n")
    print(report)
