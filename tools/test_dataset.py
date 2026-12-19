import io
import sys
import json
from pathlib import Path
import unittest
import zipfile
import tempfile
import csv
sys.path.insert(0,str(Path(__file__).parent))
from dataset import validate, rows

class Validation(unittest.TestCase):
    def setUp(self):
        self.data = json.dumps(dict(info=dict(teams=['One','Two'],players={'One':['A'],'Two':['B']},
            dates=['2026-02-01'],match_type='T20'),innings=[]))

    def test_duplicates_and_dates(self):
        with zipfile.ZipFile(io.BytesIO(),'w') as target:
            errors=validate([(1,self.data),(1,self.data),(2,self.data.replace('02-01','02-31')),('x','{}')],target)
            self.assertEqual(len(errors),3)
            self.assertEqual(target.namelist(),['1.json'])

    def test_column_mapping(self):
        import openpyxl
        with tempfile.TemporaryDirectory() as tmp:
            for ext in ['csv','xlsx']:
                path=Path(tmp)/('matches.'+ext)
                table=[['number','payload'],['12',self.data]]
                if ext=='csv':
                    with path.open('w',newline='') as f:
                        csv.writer(f).writerows(table)
                else:
                    b=openpyxl.Workbook()
                    for row in table:
                        b.active.append(row)
                    b.save(path)
                self.assertEqual(list(rows(path,'number','payload')),[('12',self.data)])
