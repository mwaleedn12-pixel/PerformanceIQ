import sys
from pathlib import Path
import unittest
sys.path.insert(0,str(Path(__file__).parent))
from lines import summarize
from ml.train_model import train

class Pipeline(unittest.TestCase):
    def test_chronology(self):
        rows=[(f'2026-01-{i:02}',i,'a','T20',i,None,None) for i in range(1,26)]
        model=train(rows)
        self.assertEqual(model['split'],'2026-01-22')
        self.assertAlmostEqual(model['mae'],0)
        self.assertGreater(model['baseline_mae'],model['mae'])
        self.assertEqual(model['features']['a|T20'],23)
        changed=train(rows[:-1]+[('2026-01-25',25,'a','T20',100,None,None)])
        self.assertEqual(changed['slope'],model['slope'])
        self.assertGreater(changed['mae'],0)

    def test_empty(self):
        with self.assertRaises(ValueError):
            train([])

    def test_lines(self):
        ball=dict(batter='A',bowler='B',runs=dict(batter=4),extras=dict(noballs=1),
                  wickets=[dict(kind='run out',player_out='A')])
        innings=dict(overs=[dict(deliveries=[ball])])
        data=dict(info=dict(players=dict(one=['A'],two=['B'])),innings=[innings,dict(innings,super_over=True)])
        a,b=summarize(data,1,lambda name,_:name)
        self.assertEqual((a['runs'],a['balls'],a['outs']),(4,1,1))
        self.assertEqual((b['legal'],b['conceded'],b['wickets']),(0,5,0))
