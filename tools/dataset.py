"""Administrator preview and import. One full Cricsheet JSON document per row."""
import argparse
import csv
import json
import subprocess
import sys
import tempfile
import zipfile
from datetime import date
from pathlib import Path
from lines import summarize

def rows(path, id_column, data_column):
    if path.stat().st_size > 128*1024*1024:
        raise ValueError("Maximum file size is 128 MiB")
    ext = path.suffix.lower()
    if ext == ".json":
        yield path.stem, path.read_text(encoding="utf-8")
        return
    if ext in (".xlsx", ".zip"):
        with zipfile.ZipFile(path) as z:
            if sum(f.file_size for f in z.infolist()) > 768*1024*1024:
                raise ValueError("Expanded archive exceeds 768 MiB")
            if ext == ".zip":
                for f in z.infolist():
                    if f.filename.endswith(".json"):
                        if f.file_size>16000000:
                            raise ValueError("Oversized match")
                        yield Path(f.filename).stem,z.read(f)
                return
        import openpyxl
        book=openpyxl.load_workbook(path,read_only=True,data_only=True,keep_links=False)
        try:
            values=book.active.values
            header=list(next(values))
            for row in values:
                yield row[header.index(id_column)],row[header.index(data_column)]
        finally:
            book.close()
    elif ext == ".csv":
        csv.field_size_limit(16000000)
        with path.open(encoding="utf-8-sig",newline="") as stream:
            for row in csv.DictReader(stream):
                yield row[id_column],row[data_column]
    else:
        raise ValueError("Expected CSV, XLSX, JSON or ZIP")

def validate(records, archive):
    seen=set()
    errors=[]
    for i,(mid,raw) in enumerate(records,1):
        try:
            if not str(mid).isdecimal() or not 0<int(mid)<2**63:
                raise ValueError("Expected positive integer match ID")
            mid=int(mid)
            if mid in seen:
                raise ValueError("Duplicate match ID")
            seen.add(mid)
            data=json.loads(raw)
            info=data["info"]
            day=date.fromisoformat(info["dates"][0])
            if len(info["teams"])!=2 or set(info["teams"])!=set(info["players"]):
                raise ValueError("Check lineups and teams")
            if not info.get("match_type") or not isinstance(data.get("innings"),list):
                raise ValueError("Missing match type or innings")
            facts=summarize(data,mid,lambda name,ids:ids.get(name,name))
            if not facts or len({r["player_id"] for r in facts})!=len(facts):
                raise ValueError("Missing or duplicate players")
            if i<=5:
                print(mid,day,info["teams"],len(facts),"player lines")
            archive.writestr(str(mid)+".json",raw)
        except (TypeError,ValueError,IndexError,KeyError,AttributeError) as err:
            errors.append(f"Row {i}: {err}")
    if not seen:
        errors.append("No valid match identifiers")
    return errors

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("file",type=Path,nargs="?")
    parser.add_argument("--id",default="match_id")
    parser.add_argument("--data",default="full_data")
    parser.add_argument("--upload",action="store_true")
    args=parser.parse_args()
    if args.file is None:
        from tkinter.filedialog import askopenfilename
        selection=askopenfilename(filetypes=[("Cricket data","*.csv *.xlsx *.json *.zip")])
        if not selection:
            sys.exit(0)
        args.file=Path(selection)
    with tempfile.TemporaryDirectory() as folder:
        target=Path(folder)/"validated.zip"
        with zipfile.ZipFile(target,"w",zipfile.ZIP_DEFLATED) as z:
            errors=validate(rows(args.file,args.id,args.data),z)
            print(len(z.namelist()),"valid matches,",len(errors),"errors")
        if errors:
            sys.exit("\n".join(errors))
        if args.upload:
            subprocess.run([sys.executable,str(Path(__file__).with_name("import_cricsheet.py")),str(target)],check=True)
        else:
            print("Preview only. No remote writes.")
