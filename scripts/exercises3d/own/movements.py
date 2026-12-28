"""Overlo4d's own movements, built from the sets before them. Runs last, so it can copy their finished machines."""
import copy
from lib import *
from gear import FRAME, STEEL, PAD, DARK, RUBBER, BAND
from gym import Piece
from sets.a_squat import smith, RAIL, SIDES_, UP_, FEET, back_bar
from sets.b_lunge import split, BACK, BB, M as SPLIT_MUSCLES
from sets.c_legs import nordic
from sets.d_hinge import rdl, HM, thrust, HB, GM, on_hips
from sets.f_bench import fly, cables
from sets.h_press import push, OHP, STAND
from sets.j_arms import over
from sets.s_machines import on_bench, seat_on, pads

FIRST = len(ALL)

def like(source, name, muscle=None, keys=None, base=None, modes=None, **entry):
    """A new exercise that starts as a copy of a finished one. base and modes are added to what it has."""
    old = next(e for e in ALL if e['name'] == source)
    new = {k: v for k, v in old.items() if k != 'spec'}; spec = old['spec']
    new['spec'] = dict(base={**spec['base'], **(base or {})}, keys=copy.deepcopy(keys or spec['keys']), times=spec['times'], flow=spec['flow'], modes={**spec['modes'], **(modes or {})})
    if 'seconds' in entry or 'times' in entry: new['spec']['times'] = entry.pop('times', spec['times'])
    new.update(name=name, id=slug(name), **entry)
    if muscle: new['muscles'] = muscles(muscle)
    ALL.append(new); return new

def family(set_name): ALL[-1]['set'] = set_name      # which common mistakes it gets
def on_smith(): ALL[-1]['spec']['modes'].update(rail=RAIL, ghost=True)

# --- copies with one thing changed
like('Barbell Bench Press', 'Paused Barbell Bench Press', seconds=5.2, times=rep((.04, .36, .66, .95)))
like('Barbell Squat', 'Barbell Overhead Squat', 'q g.8 sd.6 co.5 ub.45 ad.4', [dict(drop=.004, lean=2, bar=(.60, -.02)), dict(drop=.235, lean=22, bar=(.60, -.07))],
     base=dict(gw=.27, el=(1, -.4, .3), th=(-1, 0, 0)), modes=dict(barf='front2', load=.3), rig='overhead', prop='bar', seconds=4.4)
push('Barbell Push Press', [OHP[0], {**OHP[0], 'drop': .075, 'lean': 4}, OHP[1]], 'bar', base=dict(gw=.152), arm='bar', barf='front2'); family('h_press')

# --- on the Smith machine
thrust('Smith Machine Hip Thrust', GM, HB, prop='bar-heavy', arm='bar', barf='hips', gear=lambda g: (on_hips(g), smith(g)), zbar=True); family('d_hinge'); on_smith()
rdl('Smith Machine Romanian Deadlift', HM, gear=smith); family('d_hinge'); on_smith()
split('Smith Machine Split Squat', SPLIT_MUSCLES, {**BACK, 'pin': (0, 0, .02)}, zpin='hands', gear=smith, **BB); family('b_lunge'); on_smith()

# --- cables and benches
fly('Cable Incline Chest Fly', 'ch.9 fd.7 bi.25', a=30, prop=None, held=None, rig='grip', gear=cables()); family('f_bench'); on_bench(ALL[-1], 'bench-30')

def preacher_cable(g):
    g.place(g.piece); g.bar(); low = g.tower(g.mid(0)[2] + .55, .16, back=1); g.cable(low, lambda i: g.mid(i))
like('EZ Bar Preacher Curl', 'Cable Preacher Curl', prop=None, held=None, gear=preacher_cable, rig='grip')

def pulldown_underhand():
    P = Piece('lat-pulldown', turn=180); seat = P.spot('^seat pad', 'uphol'); ends = P.spots('^lat bar', 'grips')
    sit = pads(P, (('pelvis', 'thigh'), seat, UP_, None)) + [('hips', lambda sw, p: V(0, 0, -.52), (0, 0, 1))]; base = dict(hip=(0, .62, -.52), fw=.13, fo=12, fz=-.10, kn=(.25, .4, 1), nod=-4)
    keys = [dict(sw=.10, lean=-4, sh=(0, .012, 0), el=(.35, -1, .45)), dict(sw=.84, lean=-17, sh=(0, -.022, -.008), el=(.4, -1, .1))]
    like('Narrow Pulldown', 'Reverse Grip Lat Pulldown', 'la bi.8 ub.7 fa.4')
    seat_on('Reverse Grip Lat Pulldown', P, keys, base, sit, ends, lambda k, sw: {'pull': sw}, (-1, 0, 0), slide=.14, own=.10, camera=(1, .20, .8)); family('l_pulls')
pulldown_underhand()

# --- standing
def pull_apart(g): g.handle('L', .03); g.handle('R', .03); g.stretch(lambda i: g.grip('L', i), lambda i: g.grip('R', i), .026)
like('Cable Crossover Rear Delt Fly', 'Band Pull-Apart', 'rd ub.8 tp.5 sd.3', [dict(u=(.10, .02, 1), el=(1, -.4, 0), eb=8, tw=20), dict(u=(1, -.02, .16), el=(0, -.6, -1), eb=10, tw=20)],
     base=dict(lean=0), gear=pull_apart, camera=(.55, .25, 1)); family('i_raise')
over('EZ Bar Overhead Tricep Extension', None, tw=158, base=dict(u=(-.06, 1, .22), lean=4), prop='ez', root='fix' if False else 'high'); family('j_arms')

def leg_post(g):
    """A post with a pad in front of the thighs and a roller behind the working ankle."""
    thigh = g.at('kneeL', 0); z = thigh[2] + .16; top = g.at('hips', 0)[1] + .20
    g.beam([0, 0, z + .10], [0, top, z + .10], .08); g.box([0, .02, z + .20], [.62, .04, .34])
    g.tube([-.24, thigh[1] + .12, z - .02], [.24, thigh[1] + .12, z - .02], .055, PAD); g.beam([0, thigh[1] + .12, z - .02], [0, thigh[1] + .12, z + .10], .05)
    y = g.grip('L', 0)[1]; hz = g.grip('L', 0)[2]; g.tube([-.34, y, hz], [.34, y, hz], .018, RUBBER); g.beam([0, top, z + .10], [0, y, hz], .05)
    roll = g.roller(.86, -.085, sides='L'); axle = V(.30, thigh[1], thigh[2] + .02)
    g.move(1, .045, .045, FRAME, lambda i: axle, lambda i: V(.30, *roll(i)[1:])); g.rod(lambda i: V(.30, *roll(i)[1:]), lambda i: roll(i), .014); g.beam([.30, axle[1], axle[2]], [.04, axle[1], z + .10], .05)
ex('Standing Leg Curl', 'h ca.35 g.3', [dict(kbL=34), dict(kbL=112)], 3.4, REP, {**STAND, 'lean': 8, 'u': (.12, -.80, .60), 'el': (.6, -1, -.4), 'eb': 70, 'tw': 90, 'fwR': .07, 'hfL': 2, 'haL': 2, 'apL': -20},
   legL='fk', lf='w', rig='grip', gear=leg_post, camera=(1, .2, .35)); family('c_legs')

like('Machine Leg Extension', 'Single-Leg Extension', keys=[dict(kbL=80, apL=-5, kbR=80), dict(kbL=12, apL=-12, kbR=80)])

def safety_bar(g):
    """A yoked bar across the upper back, its handles coming forward to the hands."""
    g.handles()
    neck = lambda i: g.at('neck', i) + g.M[i][g.J.index('chest')][:, :3] @ V(0, -.02, -.085)
    for s, k in SIDES_:
        yoke = lambda i, s=s: neck(i) + V(s * .17, 0, 0); end = lambda i, s=s: neck(i) + V(s * .72, -.10, -.02)
        g.rod(neck, yoke, .030, FRAME); g.rod(yoke, end, .016)
        g.rod(yoke, lambda i, k=k: g.grip(k, i), .022, PAD)
        g.move(0, .40, .40, RUBBER, lambda i, end=end, s=s: end(i) - V(s * .10, 0, 0), lambda i, end=end, s=s: end(i) - V(s * .045, 0, 0))
like('Barbell Squat', 'Safety Bar Squat', 'q g.9 ub.45 lb.4 ad.5', base=dict(h=(-.035, -.14, .24), th=(0, 1, 0), el=(.6, -1, -.2)),
     modes=dict(arm='ik', af='c'), prop=None, held=None, gear=safety_bar, rig='grip')

def glute_ham(g):
    """Round pads under the thighs and a plate behind the feet."""
    k = g.at('kneeL', 0); y = k[1]
    g.tube([-.30, y - .13, k[2] + .12], [.30, y - .13, k[2] + .12], .085, PAD); g.beam([0, .05, k[2] + .12], [0, y - .20, k[2] + .12], .09)
    a = g.at('ankleL', 0); g.box([0, a[1], a[2] - .14], [.52, .36, .05], DARK)
    g.tube([-.22, a[1] + .085, a[2] + .03], [.22, a[1] + .085, a[2] + .03], .045, PAD); g.beam([0, .05, a[2] - .16], [0, a[1], a[2] - .16], .07); g.beam([0, .05, a[2] - .30], [0, .05, k[2] + .55], .08)
    g.box([0, .025, a[2] - .30], [.60, .05, .08]); g.box([0, .025, k[2] + .55], [.60, .05, .08])
like('Nordic Hamstring Curl', 'Glute-Ham Raise', 'h g.5 ca.4 lb.35', [{**nordic(2), **CHEST}, {**nordic(80), **CHEST}], gear=glute_ham, modes=dict(raised=lambda S: .46 * S))

OWN = [e['id'] for e in ALL[FIRST:]]
