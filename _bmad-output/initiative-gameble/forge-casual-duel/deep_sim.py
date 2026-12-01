"""Does the duel have depth on real decks, or was the one-ply planner too weak to show it?

A rollout planner: for each possible shot it plays N endings (both sides at instinct) and keeps
the shot that wins most. It never sees the opponent's hidden queue: each ending replaces it with
the tail of a deck drawn from the same pool (shields first, so the tail holds the hitters).
It plays against the instinct player, on the decks of budget_sim.py (production collections) and,
for calibration, on the average random decks of study.py.

  python3 deep_sim.py catalog.csv holdings.csv
"""
import random
import sys
from multiprocessing import Pool

from budget_sim import FIRST_EXTRA, build_pool, load, newcomer
from order_sim import FRONT, INSTINCT, RULES, play, score
from study import Side, make_loadout, moves

ROLLOUTS = 32


def instinct_move(me, opp, rng):
    return max(moves(me, opp, FRONT), key=lambda m: (m[2], m[3], rng.random()))


def clone(side):
    copy = Side.__new__(Side)
    copy.queue, copy.hand, copy.life = list(side.queue), list(side.hand), side.life
    return copy


def shoot(me, opp, move, rng):
    i, j, c, dmg = move
    me.hand.pop(i)
    if rng.random() < c:
        opp.life -= dmg
        if j is not None:
            opp.hand.pop(j)
            opp.refill()
        if opp.life <= 0:
            return True
    me.refill()
    return False


def finish(sides, turn, rng):
    while True:
        me, opp = sides[turn], sides[1 - turn]
        if me.hand and shoot(me, opp, instinct_move(me, opp, rng), rng):
            return turn
        if not sides[0].hand and not sides[1].hand:
            if sides[0].life == sides[1].life:
                return None
            return 0 if sides[0].life > sides[1].life else 1
        turn = 1 - turn


def rollout_move(me, opp, rng, pool):
    options = moves(me, opp, FRONT)
    if len(options) == 1:
        return options[0]
    seeds = [rng.random() for _ in range(ROLLOUTS)]
    best, best_value = None, -1.0
    for move in options:
        value = 0.0
        for seed in seeds:
            r = random.Random(seed)
            mine, theirs = clone(me), clone(opp)
            if theirs.queue:
                tail = r.choice(r.choice(pool))[8 - len(theirs.queue):]
                theirs.queue = list(tail)
            if shoot(mine, theirs, move, r):
                value += 1
                continue
            w = finish([mine, theirs], 1, r)
            value += 1 if w == 0 else (0.5 if w is None else 0)
        if value > best_value:
            best, best_value = move, value
    return best


def duel(decks, life, rng, first, pool):
    sides = [Side(decks[0], life), Side(decks[1], life)]
    sides[1 - first].life += FIRST_EXTRA
    turn = first
    while True:
        me, opp = sides[turn], sides[1 - turn]
        if me.hand:
            move = rollout_move(me, opp, rng, pool) if turn == 0 else instinct_move(me, opp, rng)
            if shoot(me, opp, move, rng):
                return turn
        if not sides[0].hand and not sides[1].hand:
            if sides[0].life == sides[1].life:
                return None
            return 0 if sides[0].life > sides[1].life else 1
        turn = 1 - turn


def chunk(task):
    pool, life, seed, n = task
    rng = random.Random(seed)
    win = 0.0
    for g in range(n):
        decks = [rng.choice(rng.choice(pool)), rng.choice(rng.choice(pool))]
        win += score(duel(decks, life, rng, g % 2, pool))
    return win, n


def random_pool(n=600):
    rng = random.Random(3)
    return [[sorted(make_loadout(rng, "budget"), key=RULES["shields_first"])] for _ in range(n)]


if __name__ == "__main__":
    by_tier, veterans, _ = load(sys.argv[1], sys.argv[2])
    rng = random.Random(1)
    newcomers = [newcomer(rng, by_tier) for _ in range(300)]
    games = int(sys.argv[3]) if len(sys.argv) > 3 else 2400
    with Pool(12) as workers:
        setups = [("average random decks (forge)", None, 12)] + [
            (f"real decks, budget {b}", b, life) for b, life in ((88, 12), (104, 12), (120, 12), (160, 12), (160, 9))]
        for label, budget, life in setups:
            if budget is None:
                pool = random_pool()
            else:
                pool = [d for d in workers.map(build_pool, [(c, budget, 7) for c in veterans + newcomers]) if d]
            parts = workers.map(chunk, [(pool, life, 990 + k, games // 12) for k in range(12)])
            win, total = (sum(p[i] for p in parts) for i in range(2))
            print(f"  {label}, first shooter {life} life: rollout planner vs instinct {win / total:.3f} ({int(total)} duels)", flush=True)
