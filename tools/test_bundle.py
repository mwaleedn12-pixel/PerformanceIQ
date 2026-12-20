from pathlib import Path
import sys
import unittest
sys.path.insert(0,str(Path(__file__).parent))
from bundle import facts


class BundleFacts(unittest.TestCase):
    def test_multiday_milestones_and_fielding(self):
        # One batter in two innings with separate milestones and a super over.
        def innings(runs, kind, super_over=False):
            balls = [dict(batter='A', non_striker='C', bowler='B',
                          runs=dict(total=4,batter=4)) for _ in range(runs//4)]
            balls[-1]['wickets'] = [dict(kind=kind,player_out='A',fielders=[dict(name='D')])]
            return dict(team='First',overs=[dict(over=0,deliveries=balls)],super_over=super_over)
        match = dict(info=dict(match_type='Test'),innings=[
            innings(52,'run out'),innings(104,'stumped'),innings(20,'caught',True)])
        scores, stats, _ = facts(match)
        self.assertEqual(scores,[['First',52,1,0],['First',104,1,1]])
        self.assertEqual([stats['A'][k] for k in ('bat','runs','high','hundreds','fifties','outs')],
                         [2,156,104,1,1,2])
        self.assertEqual(stats['C']['bat'],2)
        self.assertEqual(stats['D']['runouts'],1)
        self.assertEqual(stats['D']['stumpings'],1)
        self.assertEqual(stats['B']['best'],1)
        self.assertEqual(stats['B']['cost'],104)

    def test_phase_and_extras(self):
        balls = [dict(batter='A',bowler='B',extras=dict(wides=2),runs=dict(total=2,batter=0)),
                 dict(batter='A',bowler='B',runs=dict(total=4,batter=4,non_boundary=True))]
        game = dict(info=dict(match_type='T20'),innings=[dict(team='First',penalty_runs=dict(pre=5),
                 overs=[dict(over=15,deliveries=balls)])])
        scores, stats, phases = facts(game)
        self.assertEqual(scores[0][1],11)
        self.assertEqual(phases['A'],[0,0,0,0,4,1])
        self.assertEqual(stats['B']['conceded'],6)
        self.assertEqual(stats['A']['fours'],0)
        self.assertEqual(stats['B']['legal'],1)
