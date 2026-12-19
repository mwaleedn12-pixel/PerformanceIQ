"""Idempotently import a Cricsheet JSON zip into the PerformanceIQ Supabase project.

Requires SUPABASE_URL and SUPABASE_SECRET_KEY environment variables. If the
secret key is not present, it is requested interactively and is never echoed.
The secret key is server-side only; do not add it to Flutter or Git.
"""

from __future__ import annotations

from lines import summarize
import argparse
import getpass
import json
import os
import sys
import time
import urllib.error
import urllib.request
import uuid
import zipfile
from collections import defaultdict
from datetime import date
from pathlib import Path
from typing import Any


SOURCE_NAME = "Cricsheet"
SOURCE_LICENSE = "Open Data Commons Attribution License (ODC-By 1.0)"
SOURCE_URL = "https://cricsheet.org/matches/"
BATCH_SIZE = 20


def check_api(base_url: str, secret: str) -> None:
    """Confirm the key reaches this project's Data API and the table is exposed."""
    url = f"{base_url.rstrip('/')}/rest/v1/cricket_players?select=player_id&limit=1"
    request = urllib.request.Request(
        url,
        headers={"apikey": secret, "Accept": "application/json"},
        method="GET",
    )
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            if response.status != 200:
                raise RuntimeError(f"Supabase player-table preflight returned HTTP {response.status}.")
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", errors="replace").strip()
        request_id = error.headers.get("sb-request-id") or error.headers.get("x-request-id")
        suffix = f" Request ID: {request_id}." if request_id else ""
        message = detail[:800] if detail else "The response body was empty."
        raise RuntimeError(
            f"Supabase preflight failed with HTTP {error.code}: {message}{suffix} "
            "Confirm the secret key and project URL belong to the same project, the migration created cricket_players, and public is exposed in Data API settings."
        ) from error
    print("Supabase Data API and cricket_players table are reachable.")


def post_rows(base_url: str, secret: str, table: str, rows: list[dict[str, Any]]) -> None:
    if not rows:
        return
    endpoint = f"{base_url.rstrip('/')}/rest/v1/{table}?on_conflict="
    conflict_key = "match_id,player_id" if table=="match_lines" else "match_id" if table == "cricket_matches" else "player_id"
    request = urllib.request.Request(
        endpoint + conflict_key,
        data=json.dumps(rows, separators=(",", ":")).encode("utf-8"),
        headers={
            "apikey": secret,
            "Content-Type": "application/json",
            "Prefer": "resolution=ignore-duplicates,return=minimal" if table=="cricket_players" else "resolution=merge-duplicates,return=minimal",
        },
        method="POST",
    )
    for attempt in range(6):
        try:
            with urllib.request.urlopen(request, timeout=90) as response:
                if response.status not in (200, 201, 204):
                    raise RuntimeError(f"Supabase returned HTTP {response.status} for {table}")
                return
        except urllib.error.HTTPError as error:
            detail = error.read().decode("utf-8", errors="replace")
            if error.code in (429, 500, 502, 503, 504) and attempt < 5:
                time.sleep(2**attempt)
                continue
            request_id = error.headers.get("sb-request-id") or error.headers.get("x-request-id")
            error_code = error.headers.get("sb-error-code")
            content_type = error.headers.get("content-type")
            diagnostics = []
            if error_code:
                diagnostics.append(f"Supabase error code: {error_code}")
            if request_id:
                diagnostics.append(f"Request ID: {request_id}")
            if content_type:
                diagnostics.append(f"Response type: {content_type}")
            if detail.strip():
                diagnostics.append(detail.strip()[:1000])
            else:
                diagnostics.append("Supabase returned an empty error body.")
            diagnostics.append(
                "Check that the SQL migration ran successfully in this same project and that its Data API exposes the public schema."
            )
            raise RuntimeError(
                f"Supabase rejected the {table} batch (HTTP {error.code}). " + " ".join(diagnostics)
            ) from error
        except (urllib.error.URLError, TimeoutError) as error:
            if attempt == 5:
                raise RuntimeError(f"Could not reach Supabase while importing {table}: {error}") from error
            time.sleep(2**attempt)


def extract_match(match_id: int, info: dict[str, Any], full_data: dict[str, Any]) -> dict[str, Any]:
    teams = info.get("teams") or []
    event = info.get("event") or {}
    outcome = info.get("outcome") or {}
    dates = info.get("dates") or []
    match_date = date.fromisoformat(str(dates[0])) if dates else None
    return {
        "match_id": match_id,
        "match_date": match_date.isoformat() if match_date else None,
        "gender": info.get("gender"),
        "match_type": info.get("match_type") or "T20",
        "season": str(info.get("season")) if info.get("season") is not None else None,
        "event_name": event.get("name"),
        "venue": info.get("venue"),
        "city": info.get("city"),
        "teams": teams,
        "winner": outcome.get("winner"),
        "outcome": outcome,
        "full_data": full_data,
        "source_name": SOURCE_NAME,
        "source_license": SOURCE_LICENSE,
    }


def player_key(name: str, registered_ids: dict[str, str]) -> str:
    if name in registered_ids:
        return registered_ids[name]
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f"cricsheet-person:{name.casefold()}"))


def main() -> int:
    parser = argparse.ArgumentParser(description="Import Cricsheet JSON matches into Supabase")
    parser.add_argument("archive", type=Path, help="Path to the Cricsheet *_json.zip archive")
    parser.add_argument("--limit", type=int, help="Import only the first N matches (for a small initial load)")
    args = parser.parse_args()

    base_url = os.environ.get("SUPABASE_URL", "https://xiytslnscinehqvczxux.supabase.co").strip()
    secret = (os.environ.get("SUPABASE_SECRET_KEY") or getpass.getpass("Supabase secret key (input hidden): ")).strip()
    if not secret.strip():
        print("A Supabase secret key is required.", file=sys.stderr)
        return 2
    if not secret.startswith("sb_secret_"):
        print("Use the server-side Supabase secret key (it starts with sb_secret_), not the publishable key.", file=sys.stderr)
        return 2
    if not args.archive.is_file():
        print(f"Archive not found: {args.archive}", file=sys.stderr)
        return 2

    check_api(base_url, secret)

    matches: list[dict[str, Any]] = []
    lines = []
    seen = set()
    people: dict[str, dict[str, Any]] = {}
    with zipfile.ZipFile(args.archive) as archive:
        entries = sorted((entry for entry in archive.infolist() if entry.filename.lower().endswith(".json")), key=lambda item: item.filename)
        if args.limit is not None:
            entries = entries[: max(0, args.limit)]
        for entry in entries:
            try:
                if entry.file_size > 16000000 or entry.compress_size == 0:
                    raise ValueError("Invalid or oversized match")
                match_data = json.loads(archive.read(entry).decode("utf-8"))
                info = match_data.get("info") or {}
                match_id = int(Path(entry.filename).stem)
                if match_id in seen or not info.get("dates") or not info.get("players"):
                    raise ValueError("Duplicate match or missing dates/players")
                seen.add(match_id)
                lines.extend(summarize(match_data, match_id, player_key))
                matches.append(extract_match(match_id, info, match_data))

                registered_ids = (info.get("registry") or {}).get("people") or {}
                year = int(str((info.get("dates") or [""])[0])[:4]) if info.get("dates") else None
                match_format = str(info.get("match_type") or "T20")
                for team, names in (info.get("players") or {}).items():
                    for name in names:
                        identifier = player_key(name, registered_ids)
                        row = people.setdefault(identifier, {
                            "player_id": identifier,
                            "name": name,
                            "teams": set(),
                            "formats": set(),
                            "first_year": year,
                            "last_year": year,
                            "match_count": 0,
                            "source_name": SOURCE_NAME,
                            "source_license": SOURCE_LICENSE,
                        })
                        row["teams"].add(team)
                        row["formats"].add(match_format)
                        row["match_count"] += 1
                        row["first_year"] = min(filter(None, [row["first_year"], year]), default=None)
                        row["last_year"] = max(filter(None, [row["last_year"], year]), default=None)
            except (ValueError, KeyError, TypeError, json.JSONDecodeError) as error:
                raise RuntimeError(f"Invalid Cricsheet file {entry.filename}: {error}") from error

    if not matches:
        print("No JSON matches were found in the archive.", file=sys.stderr)
        return 2

    print(f"Importing {len(matches):,} matches and {len(people):,} distinct player records from {args.archive.name}.")
    player_rows = [
        {**row, "teams": sorted(row["teams"]), "formats": sorted(row["formats"])}
        for row in people.values()
    ]
    for offset in range(0, len(player_rows), BATCH_SIZE):
        post_rows(base_url, secret, "cricket_players", player_rows[offset : offset + BATCH_SIZE])
    print("Player directory imported.")

    for offset in range(0, len(matches), BATCH_SIZE):
        post_rows(base_url, secret, "cricket_matches", matches[offset : offset + BATCH_SIZE])
        completed = min(offset + BATCH_SIZE, len(matches))
        print(f"Matches imported: {completed:,}/{len(matches):,}")
    for offset in range(0, len(lines), 500):
        post_rows(base_url, secret, "match_lines", lines[offset:offset+500])
    request = urllib.request.Request(base_url.rstrip("/") + "/rest/v1/rpc/refresh_directory",
        data=b"{}", headers={"apikey":secret,"Content-Type":"application/json"})
    with urllib.request.urlopen(request, timeout=120):
        print("Directory refreshed.")
    print(f"Done. Source: {SOURCE_URL} · License: {SOURCE_LICENSE}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except RuntimeError as error:
        print(f"Import failed: {error}", file=sys.stderr)
        raise SystemExit(1) from None
