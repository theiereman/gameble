"""Duel depth on real decks: which rule change brings back skill against the instinct player?

Engine of the casual duel (front row 3, chance ATQ/(ATQ+DEF), a hit destroys and overflows,
first shooter 12 life, second 11) with optional variants:
  cost      card cost in the deck budget: "linear" ATQ+DEF, "convex" ATQ²+DEF², "max" 2·max(ATQ, DEF)
  riposte   on a miss the target strikes the shooter's life: "overflow" max(0, its ATQ − shooter DEF),
            "full" its whole ATQ; shown before the shot
  to_front  the shooting card is not spent: it moves to the front of its own row (shots capped at 16)
Decks: production collections (18 veterans, 300 newcomers of 150 pulls), built at their best within
the budget under the variant's cost, shields first. Skill: a rollout planner (32 endings per shot,
never sees the hidden queue) against instinct (highest chance, then damage, then least riposte).

  python3 variants_sim.py catalog.csv holdings.csv
"""
import os
import random
import sys
from collections import defaultdict
from multiprocessing import Pool

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "forge-casual-duel"))
from budget_sim import RECIPES, load, newcomer  # noqa: E402

FRONT, HAND, ROLLOUTS, CAP = 3, 4, 32, 16
COSTS = {
    "linear": lambda a, d: a + d,
    "convex": lambda a, d: a * a + d * d,
    "max": lambda a, d: 2 * max(a, d),
}


class Side:
    __slots__ = ("queue", "hand", "life")

    def __init__(self, cards, life):
        self.queue, self.hand, self.life = list(cards), [], life
        self.refill()

    def refill(self):
        while len(self.hand) < HAND and self.queue:
            self.hand.append(self.queue.pop(0))

    def clone(self):
        c = Side.__new__(Side)
        c.queue, c.hand, c.life = list(self.queue), list(self.hand), self.life
        return c


def riposte(rule, target, shooter):
    if rule == "overflow":
        return max(0, target[0] - shooter[1])
    if rule == "full":
        return target[0]
    return 0


def options(me, opp, v):
    out = []
    exposed = not opp.hand and not opp.queue
    for i, card in enumerate(me.hand):
        a = card[0]
        if exposed:
            out.append((i, None, 1.0, a, 0))
        else:
            for j, target in enumerate(opp.hand[:FRONT]):
                out.append((i, j, a / (a + target[1]), max(0, a - target[1]), riposte(v["riposte"], target, card)))
    return out


def instinct(me, opp, v, rng):
    return max(options(me, opp, v), key=lambda m: (m[2], m[3], -m[4], rng.random()))


def shoot(me, opp, move, v, rng):
    """Returns +1 if the shooter wins, -1 if the shooter falls, else 0."""
    i, j, c, dmg, rip = move
    card = me.hand.pop(i)
    if rng.random() < c:
        opp.life -= dmg
        if j is not None:
            opp.hand.pop(j)
            opp.refill()
        if opp.life <= 0:
            return 1
    elif rip:
        me.life -= rip
        if me.life <= 0:
            if v.get("riposte_spares"):
                me.life = 1
            else:
                return -1
    if v["to_front"]:
        me.hand.insert(0, card)
    else:
        me.refill()
    return 0


def over(sides, shots, v):
    if v["to_front"]:
        return shots >= CAP or (not sides[0].hand and not sides[1].hand)
    return not sides[0].hand and not sides[1].hand


def on_life(sides):
    if sides[0].life == sides[1].life:
        return None
    return 0 if sides[0].life > sides[1].life else 1


def run(sides, turn, shots, v, rng, chooser):
    """Plays to the end from `turn`; chooser(side_index, me, opp) picks a move."""
    while True:
        me, opp = sides[turn], sides[1 - turn]
        if me.hand:
            result = shoot(me, opp, chooser(turn, me, opp), v, rng)
            shots += 1
            if result:
                return (turn if result > 0 else 1 - turn), shots, True
        if over(sides, shots, v):
            return on_life(sides), shots, False
        turn = 1 - turn


def rollout_move(me, opp, shots, v, rng, pool):
    moves = options(me, opp, v)
    if len(moves) == 1:
        return moves[0]
    seeds = [rng.random() for _ in range(ROLLOUTS)]
    best, best_value = None, -1.0
    for move in moves:
        value = 0.0
        for seed in seeds:
            r = random.Random(seed)
            mine, theirs = me.clone(), opp.clone()
            if theirs.queue:
                theirs.queue = list(r.choice(r.choice(pool))[8 - len(theirs.queue):])
            result = shoot(mine, theirs, move, v, r)
            if result:
                value += result > 0
                continue
            sides = [mine, theirs]
            if over(sides, shots + 1, v):
                w = on_life(sides)
            else:
                w, _, _ = run(sides, 1, shots + 1, v, r, lambda t, a, b: instinct(a, b, v, r))
            value += 1 if w == 0 else (0.5 if w is None else 0)
        if value > best_value:
            best, best_value = move, value
    return best


def duel(decks, v, rng, first, pool):
    sides = [Side(decks[0], 12), Side(decks[1], 12)]
    sides[1 - first].life -= 1
    shots_seen = [0]

    def chooser(turn, me, opp):
        shots_seen[0] += 1
        if turn == 0:
            return rollout_move(me, opp, shots_seen[0] - 1, v, rng, pool)
        return instinct(me, opp, v, rng)

    return run(sides, first, 0, v, rng, chooser)


def build(collection, recipe, budget, cost_name, rng):
    cost_of = COSTS[cost_name]
    shields, hitters = RECIPES[recipe]
    counts = defaultdict(int)
    for card in collection:
        counts[card] += 1
    items = [card for card, k in counts.items() if cost_of(*card) <= budget for _ in range(min(k, max(shields, hitters)))]
    rng.shuffle(items)
    table = np.full((shields + 1, hitters + 1, budget + 1), -np.inf)
    table[0, 0, 0] = 0.0
    taken = []
    for a, d in items:
        cost = cost_of(a, d)
        mark = np.zeros(table.shape, dtype=np.int8)
        for s in range(shields, -1, -1):
            for h in range(hitters, -1, -1):
                for role, ds, dh, value in ((1, 1, 0, d * 100 + a), (2, 0, 1, a * 100 + d)):
                    if s < ds or h < dh:
                        continue
                    candidate = table[s - ds, h - dh, : budget + 1 - cost] + value
                    better = candidate > table[s, h, cost:]
                    table[s, h, cost:][better] = candidate[better]
                    mark[s, h, cost:][better] = role
        taken.append(mark)
    final = table[shields, hitters]
    c = int(np.argmax(final))
    if final[c] == -np.inf:
        return None
    s, h, deck = shields, hitters, []
    for (a, d), mark in zip(reversed(items), reversed(taken)):
        role = mark[s, h, c]
        if role:
            deck.append((a, d))
            s, h, c = s - (role == 1), h - (role == 2), c - cost_of(a, d)
    return sorted(deck, key=lambda card: -card[1]) if len(deck) == 8 else None


def build_pool(task):
    collection, budget, cost_name, seed = task
    rng = random.Random(seed)
    return [deck for recipe in RECIPES if (deck := build(collection, recipe, budget, cost_name, rng))]


def chunk(task):
    pool, v, seed, n = task
    rng = random.Random(seed)
    win = ko = shots = 0.0
    for g in range(n):
        decks = [rng.choice(rng.choice(pool)), rng.choice(rng.choice(pool))]
        w, s, k = duel(decks, v, rng, g % 2, pool)
        win += 1 if w == 0 else (0.5 if w is None else 0)
        ko += k
        shots += s
    return win, ko, shots, n


VARIANTS = [
    ("baseline", "linear", 120, None, False),
    ("convex cost", "convex", 400, None, False),
    ("convex cost", "convex", 550, None, False),
    ("convex cost", "convex", 700, None, False),
    ("max cost", "max", 112, None, False),
    ("max cost", "max", 128, None, False),
    ("riposte overflow", "linear", 104, "overflow", False),
    ("riposte overflow", "linear", 120, "overflow", False),
    ("riposte overflow", "linear", 160, "overflow", False),
    ("riposte full", "linear", 104, "full", False),
    ("riposte full", "linear", 120, "full", False),
    ("riposte full", "linear", 160, "full", False),
    ("shooter to front", "linear", 104, None, True),
    ("shooter to front", "linear", 120, None, True),
    ("shooter to front", "linear", 160, None, True),
]

if __name__ == "__main__":
    by_tier, veterans, _ = load(sys.argv[1], sys.argv[2])
    rng = random.Random(1)
    collections = veterans + [newcomer(rng, by_tier) for _ in range(300)]
    games = int(sys.argv[3]) if len(sys.argv) > 3 else 6000
    with Pool(12) as workers:
        for label, cost_name, budget, rip, to_front in VARIANTS:
            v = {"riposte": rip, "to_front": to_front}
            pool = [d for d in workers.map(build_pool, [(c, budget, cost_name, 7) for c in collections]) if d]
            parts = workers.map(chunk, [(pool, v, 990 + k, games // 12) for k in range(12)])
            win, ko, shots, total = (sum(p[i] for p in parts) for i in range(4))
            example = pool[0][-1]
            print(f"  {label:<17} cost {cost_name:<6} budget {budget:>3} | planner vs instinct {win / total:.3f} "
                  f"| KO {ko / total:.2f} shots {shots / total:.1f} | deck {example}", flush=True)
