"""Ceiling check: a Monte Carlo rollout player (plans by playing each move out many times,
the opponent's hidden queue resampled) against the instinct player."""
import copy
import random
import sys
from duel_sim import Side, moves, p_instinct, random_loadout

def apply(me, opp, m, rng):
    i, j, c, dmg = m
    me.hand.pop(i)
    if rng.random() < c:
        opp.life -= dmg
        if j is not None:
            opp.hand.pop(j)
            opp.refill()
    me.refill()

def finish(sides, turn, rng):
    while True:
        me, opp = sides[turn], sides[1 - turn]
        if me.hand:
            apply(me, opp, p_instinct(me, opp, rng), rng)
            if opp.life <= 0:
                return turn
        if not sides[0].hand and not sides[1].hand:
            if sides[0].life == sides[1].life:
                return None
            return 0 if sides[0].life > sides[1].life else 1
        turn = 1 - turn

def make_rollout(n):
    def p(me, opp, rng):
        best, best_v = None, -1
        for m in moves(me, opp):
            v = 0
            for _ in range(n):
                a, b = copy.deepcopy(me), copy.deepcopy(opp)
                b.queue = [(rng.randint(1, 10), rng.randint(1, 10)) for _ in b.queue]
                apply(a, b, m, rng)
                if b.life <= 0:
                    v += 1
                    continue
                w = finish([a, b], 1, rng)
                v += 1 if w == 0 else (0.5 if w is None else 0)
            if v > best_v:
                best, best_v = m, v
        return best
    return p

def play(pols, life, rng, first, bonus=0):
    sides = [Side(random_loadout(rng), life), Side(random_loadout(rng), life)]
    sides[1 - first].life += bonus
    turn = first
    while True:
        me, opp = sides[turn], sides[1 - turn]
        if me.hand:
            apply(me, opp, pols[turn](me, opp, rng), rng)
            if opp.life <= 0:
                return turn
        if not sides[0].hand and not sides[1].hand:
            if sides[0].life == sides[1].life:
                return None
            return 0 if sides[0].life > sides[1].life else 1
        turn = 1 - turn

if __name__ == "__main__":
    life, games, n = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3])
    rng = random.Random(3)
    ro = make_rollout(n)
    w = fw = 0
    for g in range(games):
        first = g % 2
        r = play([ro, p_instinct], life, rng, first)
        w += 1 if r == 0 else (0.5 if r is None else 0)
    print(f"life {life}: rollout({n}) vs instinct: {w / games:.3f} over {games} games")
