"""The XCOM answer: a miss costs a turn, not life. Same harness as riposte_ko_sim.py (budget 120,
decks strongest first, two thinking players for the feel, thinker against safe instinct for skill).
  none      the rule without riposte: a miss only spends the card
  skip      every miss makes the shooter skip their next turn
  skip_if   a miss makes the shooter skip their next turn when the target's ATQ beats the shooting
            card's DEF; shown on the target before the shot ('Raté : tour perdu')
  overflow  the damped riposte of riposte_ko_sim.py, at lower life

  python3 skip_sim.py catalog.csv holdings.csv
"""
import random
import sys
from multiprocessing import Pool

import riposte_ko_sim as rk
import variants_sim as vs
from budget_sim import load, newcomer

SKIPS = ("skip", "skip_if")
_riposte_of, _shoot = rk.riposte_of, rk.shoot


class Side(vs.Side):
    __slots__ = ("skip",)

    def __init__(self, cards, life):
        super().__init__(cards, life)
        self.skip = False

    def clone(self):
        c = Side.__new__(Side)
        c.queue, c.hand, c.life, c.skip = list(self.queue), list(self.hand), self.life, self.skip
        return c


def riposte_of(rule, target, card, me, i):
    if rule == "none":
        return 0
    if rule == "skip":
        return 1
    if rule == "skip_if":
        return int(target[0] > card[1])
    return _riposte_of(rule, target, card, me, i)


def shoot(me, opp, move, v, rng):
    if v["riposte"] not in SKIPS:
        return _shoot(me, opp, move, v, rng)
    i, j, c, dmg, rip = move
    me.hand.pop(i)
    if rng.random() < c:
        opp.life -= dmg
        if j is not None:
            opp.hand.pop(j)
            opp.refill()
        if opp.life <= 0:
            return 1
    elif rip:
        me.skip = True
    me.refill()
    return 0


def run(sides, turn, shots, v, rng, chooser):
    while True:
        me, opp = sides[turn], sides[1 - turn]
        if me.skip:
            me.skip = False
        elif me.hand:
            result = shoot(me, opp, chooser(turn, me, opp), v, rng)
            shots += 1
            if result:
                return (turn if result > 0 else 1 - turn), shots, result
        if not sides[0].hand and not sides[1].hand:
            return vs.on_life(sides), shots, 0
        turn = 1 - turn


def install():
    rk.install()
    rk.riposte_of = riposte_of
    vs.shoot, vs.run = shoot, run


def chunk(task):
    pool, v, mirror, seed, n = task
    install()
    rng = random.Random(seed)
    count = [0]

    def chooser(turn, me, opp):
        count[0] += 1
        if turn == 0 or mirror:
            return vs.rollout_move(me, opp, count[0] - 1, v, rng, pool)
        return rk.safe_instinct(me, opp, v, rng)

    acc = dict(win=0.0, first=0.0, ko=0, rip=0, draw=0, shots=0, n=n)
    for g in range(n):
        first = g % 2
        sides = [Side(d, v["life"]) for d in (rng.choice(rng.choice(pool)), rng.choice(rng.choice(pool)))]
        sides[1 - first].life -= 2
        count[0] = 0
        w, s, result = run(sides, first, 0, v, rng, chooser)
        acc["win"] += 1 if w == 0 else (0.5 if w is None else 0)
        acc["first"] += 0.5 if w is None else float(w == first)
        acc["ko"] += result != 0
        acc["rip"] += result < 0
        acc["draw"] += w is None
        acc["shots"] += s
    return acc


SETUPS = [("none", 14), ("none", 12), ("skip", 14), ("skip", 12), ("skip_if", 14), ("skip_if", 12),
          ("overflow", 10), ("overflow", 9)]

if __name__ == "__main__":
    by_tier, veterans, _ = load(sys.argv[1], sys.argv[2])
    rng = random.Random(1)
    collections = veterans + [newcomer(rng, by_tier) for _ in range(300)]
    games = int(sys.argv[3]) if len(sys.argv) > 3 else 3600
    with Pool(12) as workers:
        pool = [d for d in workers.map(rk.strongest_pool, [(c, rk.BUDGET, "linear", 7) for c in collections]) if d]
        for rule, life in SETUPS:
            v = {"riposte": rule, "to_front": False, "life": life}
            f = rk.total(workers.map(chunk, [(pool, v, True, 800 + k, games // 12) for k in range(12)]))
            s = rk.total(workers.map(chunk, [(pool, v, False, 700 + k, games // 12) for k in range(12)]))
            print(f"  {rule:<8} life {life}/{life - 2} | two thinkers: first {f['first']:.3f} KO {f['ko']:.2f} "
                  f"own-riposte KO {f['rip']:.2f} draw {f['draw']:.3f} shots {f['shots']:.1f} "
                  f"| thinker vs safe instinct {s['win']:.3f}", flush=True)
