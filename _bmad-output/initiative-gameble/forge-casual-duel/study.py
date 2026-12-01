"""Front row of 2 against 3: large simulation study of the casual duel core.

Rules: loadout of 8 in an ordered queue, hand of 4; the shooter aims one of their hand
cards at one of the opponent's first FRONT hand cards. Hit chance ATQ/(ATQ+DEF); a hit
destroys the target and its overflow max(0, ATQ-DEF) hits life; the shooter's card is
spent. A player with no card left is exposed: shots hit life at 100% for ATQ. Without a
KO the higher life wins; equal life is a draw. BONUS extra life goes to the second shooter.

Loadouts: 'random' draws ATQ and DEF uniformly in 1-10; 'budget' keeps only loadouts whose
total ATQ+DEF is 86-90 (the mean), as a budget would make collections equal in strength.
"""
import json
import random
import sys
from itertools import product
from multiprocessing import Pool

HAND, LOADOUT = 4, 8


def chance(a, d):
    return a / (a + d)


def make_loadout(rng, model):
    while True:
        cards = [(rng.randint(1, 10), rng.randint(1, 10)) for _ in range(LOADOUT)]
        if model == "random" or 86 <= sum(a + d for a, d in cards) <= 90:
            return cards


class Side:
    __slots__ = ("queue", "hand", "life")

    def __init__(self, cards, life):
        self.queue, self.hand, self.life = list(cards), [], life
        self.refill()

    def refill(self):
        while len(self.hand) < HAND and self.queue:
            self.hand.append(self.queue.pop(0))

    def exposed(self):
        return not self.hand and not self.queue


def moves(me, opp, front):
    out = []
    if opp.exposed():
        for i, (a, _) in enumerate(me.hand):
            out.append((i, None, 1.0, a))
    else:
        for i, (a, _) in enumerate(me.hand):
            for j, (_, d) in enumerate(opp.hand[:front]):
                out.append((i, j, chance(a, d), max(0, a - d)))
    return out


def pick(kind, params, me, opp, front, rng):
    ms = moves(me, opp, front)
    if kind == "random":
        return rng.choice(ms)
    if kind == "instinct":
        return max(ms, key=lambda m: (m[2], m[3], rng.random()))
    save, star, shield = params
    best, best_score = None, -1e18
    for m in ms:
        i, j, c, dmg = m
        s = c * (dmg + (100 if dmg >= opp.life else 0)) - save * me.hand[i][0]
        if j is not None:
            s += c * star * opp.hand[j][0]
        rest = [x for k, x in enumerate(me.hand) if k != i][:front]
        if rest and opp.hand:
            s -= shield * max(chance(oa, d) * max(0, oa - d) for oa, _ in opp.hand for _, d in rest)
        s += rng.random() * 1e-9
        if s > best_score:
            best, best_score = m, s
    return best


def play(players, front, life, bonus, model, rng, first):
    sides = [Side(make_loadout(rng, model), life), Side(make_loadout(rng, model), life)]
    sides[1 - first].life += bonus
    turn, shots = first, 0
    while True:
        me, opp = sides[turn], sides[1 - turn]
        if me.hand:
            i, j, c, dmg = pick(*players[turn], me, opp, front, rng)
            me.hand.pop(i)
            shots += 1
            if rng.random() < c:
                opp.life -= dmg
                if j is not None:
                    opp.hand.pop(j)
                    opp.refill()
                if opp.life <= 0:
                    return turn, shots, c
            me.refill()
        if not sides[0].hand and not sides[1].hand:
            if sides[0].life == sides[1].life:
                return None, shots, None
            return (0 if sides[0].life > sides[1].life else 1), shots, None
        turn = 1 - turn


def run_chunk(task):
    players, front, life, bonus, model, seed, n = task
    rng = random.Random(seed)
    acc = dict(n=0, win=0.0, draw=0, ko=0, shots=0, first=0.0, longshot=0)
    for g in range(n):
        first = g % 2
        w, s, ko_chance = play(players, front, life, bonus, model, rng, first)
        acc["n"] += 1
        acc["shots"] += s
        if w is None:
            acc["draw"] += 1
            acc["win"] += 0.5
            acc["first"] += 0.5
        else:
            acc["win"] += w == 0
            acc["first"] += w == first
        if ko_chance is not None:
            acc["ko"] += 1
            acc["longshot"] += ko_chance < 0.2
    return acc


def match(pool, players, front, life, bonus, model, n, seed):
    chunks = 12
    tasks = [(players, front, life, bonus, model, seed * 1000 + k, n // chunks) for k in range(chunks)]
    total = dict(n=0, win=0.0, draw=0, ko=0, shots=0, first=0.0, longshot=0)
    for acc in pool.map(run_chunk, tasks):
        for key in total:
            total[key] += acc[key]
    n = total["n"]
    return dict(win=total["win"] / n, draw=total["draw"] / n, ko=total["ko"] / n,
                shots=total["shots"] / n, first=total["first"] / n,
                longshot=total["longshot"] / n, n=n)


GRID = list(product([0, 0.1, 0.25, 0.5, 0.75], [0, 0.5, 1.0, 1.5], [0, 0.5, 1.0, 1.5]))


def search(pool, front, model):
    tasks = [((("skilled", p), ("instinct", None)), front, 13, 0, model, 7, 4000) for p in GRID]
    results = pool.map(run_chunk, tasks)
    scored = sorted(((acc["win"] / acc["n"], p) for acc, p in zip(results, GRID)), reverse=True)
    return scored[0][1], scored[:3]


if __name__ == "__main__":
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 48000
    out = []
    with Pool(12) as pool:
        for model in ("budget", "random"):
            for front in (2, 3):
                params, top = search(pool, front, model)
                print(f"\n### loadouts {model}, front {front}: planner params {params} (top3 {top})", flush=True)
                sk, inst, rnd = ("skilled", params), ("instinct", None), ("random", None)
                bonuses = (0, 1) if front == 2 else (0, 1, 2)
                for life in (10, 11, 12, 13, 14, 15):
                    for bonus in bonuses:
                        r_si = match(pool, (sk, inst), front, life, bonus, model, n, 11)
                        r_ir = match(pool, (inst, rnd), front, life, bonus, model, n, 12)
                        r_ii = match(pool, (inst, inst), front, life, bonus, model, n, 13)
                        r_ss = match(pool, (sk, sk), front, life, bonus, model, n, 14)
                        row = dict(model=model, front=front, life=life, bonus=bonus, params=params,
                                   planner_vs_instinct=r_si["win"], instinct_vs_random=r_ir["win"],
                                   first_instinct=r_ii["first"], first_planner=r_ss["first"],
                                   ko_instinct=r_ii["ko"], ko_planner=r_ss["ko"],
                                   shots_instinct=r_ii["shots"], shots_planner=r_ss["shots"],
                                   draw_instinct=r_ii["draw"], draw_planner=r_ss["draw"],
                                   longshot_ko_instinct=r_ii["longshot"], longshot_ko_planner=r_ss["longshot"],
                                   ko_planner_vs_instinct=r_si["ko"], n=r_si["n"])
                        out.append(row)
                        print(f"life {life:>2} +{bonus} | planner {row['planner_vs_instinct']:.3f} "
                              f"inst>rnd {row['instinct_vs_random']:.3f} | first I {row['first_instinct']:.3f} "
                              f"P {row['first_planner']:.3f} | KO I {row['ko_instinct']:.2f} P {row['ko_planner']:.2f} "
                              f"| shots I {row['shots_instinct']:.1f} P {row['shots_planner']:.1f} "
                              f"| draw P {row['draw_planner']:.3f} | KO<20% P {row['longshot_ko_planner']:.3f}",
                              flush=True)
    with open("study_results.json", "w") as f:
        json.dump(out, f, indent=1)
