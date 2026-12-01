"""Queue order: does a planner that orders its own queue beat the instinct player by more
than the study measured (about 66 %)?

Same rules and planner as study.py: budget loadouts, front row of 3, life 13 +1 and 11 +2.
A deck's order is chosen before the duel, without seeing the opponent's deck.

  rules   order rules a player could follow, each measured over 96,000 duels
  search  per-deck swap hill-climb on common scenarios, then checked on fresh ones:
          an upper bound for a player who tunes each deck by hand
"""
import random
import sys
from multiprocessing import Pool

from study import Side, make_loadout, pick

PLANNER = ("skilled", (0.25, 0.5, 1.5))
INSTINCT = ("instinct", None)
FRONT = 3
SETUPS = ((13, 1), (11, 2))
RULES = {
    "random": None,
    "shields_first": lambda c: -c[1],
    "hitters_first": lambda c: -c[0],
    "hitters_last": lambda c: c[0],
    "strongest_first": lambda c: -(c[0] + c[1]),
    "weakest_first": lambda c: c[0] + c[1],
    "tanks_first": lambda c: c[0] - c[1],
}


def ordered(deck, rule, rng):
    deck = list(deck)
    if RULES[rule] is None:
        rng.shuffle(deck)
        return deck
    return sorted(deck, key=RULES[rule])


def play(decks, players, life, bonus, rng, first):
    sides = [Side(decks[0], life), Side(decks[1], life)]
    sides[1 - first].life += bonus
    turn, shots = first, 0
    while True:
        me, opp = sides[turn], sides[1 - turn]
        if me.hand:
            i, j, c, dmg = pick(*players[turn], me, opp, FRONT, rng)
            me.hand.pop(i)
            shots += 1
            if rng.random() < c:
                opp.life -= dmg
                if j is not None:
                    opp.hand.pop(j)
                    opp.refill()
                if opp.life <= 0:
                    return turn, shots, True
            me.refill()
        if not sides[0].hand and not sides[1].hand:
            if sides[0].life == sides[1].life:
                return None, shots, False
            return (0 if sides[0].life > sides[1].life else 1), shots, False
        turn = 1 - turn


def score(winner):
    return 0.5 if winner is None else float(winner == 0)


def rules_chunk(task):
    players, rules, life, bonus, seed, n = task
    rng = random.Random(seed)
    win = first_win = ko = shots = 0.0
    for g in range(n):
        first = g % 2
        decks = [ordered(make_loadout(rng, "budget"), rules[k], rng) for k in (0, 1)]
        w, s, k = play(decks, players, life, bonus, rng, first)
        win += score(w)
        first_win += 0.5 if w is None else float(w == first)
        ko += k
        shots += s
    return win, first_win, ko, shots, n


def rules_match(pool, players, rules, life, bonus, n, seed):
    parts = pool.map(rules_chunk, [(players, rules, life, bonus, seed * 1000 + k, n // 12) for k in range(12)])
    win, first_win, ko, shots, total = (sum(p[i] for p in parts) for i in range(5))
    return win / total, first_win / total, ko / total, shots / total


def scenarios(rng, count, opp_rule):
    return [(ordered(make_loadout(rng, "budget"), opp_rule, rng), g % 2, rng.random()) for g in range(count)]


def evaluate(order, scens, life, bonus):
    total = 0.0
    for opp, first, roll_seed in scens:
        w, _, _ = play([order, opp], (PLANNER, INSTINCT), life, bonus, random.Random(roll_seed), first)
        total += score(w)
    return total / len(scens)


def search_deck(task):
    seed, start_rule, opp_rule, life, bonus, train, check = task
    rng = random.Random(seed)
    deck = make_loadout(rng, "budget")
    train_scens, check_scens = scenarios(rng, train, opp_rule), scenarios(rng, check, opp_rule)
    start = ordered(deck, start_rule, rng)
    best_rule = max((r for r in RULES if RULES[r]), key=lambda r: evaluate(ordered(deck, r, rng), train_scens, life, bonus))
    current, current_score = start, evaluate(start, train_scens, life, bonus)
    for _ in range(6):
        candidates = []
        for a in range(len(current)):
            for b in range(a + 1, len(current)):
                swapped = list(current)
                swapped[a], swapped[b] = swapped[b], swapped[a]
                candidates.append((evaluate(swapped, train_scens, life, bonus), swapped))
        top_score, top = max(candidates, key=lambda c: c[0])
        if top_score <= current_score:
            break
        current, current_score = top, top_score
    shuffled = ordered(deck, "random", rng)
    return dict(
        random=evaluate(shuffled, check_scens, life, bonus),
        start=evaluate(start, check_scens, life, bonus),
        per_deck_rule=evaluate(ordered(deck, best_rule, rng), check_scens, life, bonus),
        searched=evaluate(current, check_scens, life, bonus),
    )


if __name__ == "__main__":
    phase = sys.argv[1]
    with Pool(12) as pool:
        if phase == "rules":
            n = 96000
            for life, bonus in SETUPS:
                print(f"\n== life {life} +{bonus}: planner (order rule) vs instinct (random order)", flush=True)
                for rule in RULES:
                    win, first, ko, shots = rules_match(pool, (PLANNER, INSTINCT), (rule, "random"), life, bonus, n, 21)
                    print(f"  {rule:<16} planner {win:.3f}", flush=True)
        elif phase == "search":
            start_rule, opp_rule = sys.argv[2], sys.argv[3]
            decks = int(sys.argv[4]) if len(sys.argv) > 4 else 96
            life, bonus = SETUPS[0]
            rows = pool.map(search_deck, [(5000 + k, start_rule, opp_rule, life, bonus, 300, 3000) for k in range(decks)])
            print(f"\n== per-deck search, life {life} +{bonus}, {decks} decks, start {start_rule}, instinct order {opp_rule}")
            for key in ("random", "start", "per_deck_rule", "searched"):
                print(f"  {key:<14} planner {sum(r[key] for r in rows) / len(rows):.3f}")
        elif phase == "matrix":
            rule = sys.argv[2]
            setups = [tuple(map(int, x.split(":"))) for x in sys.argv[3].split(",")] if len(sys.argv) > 3 else SETUPS
            n = 96000
            for life, bonus in setups:
                print(f"\n== life {life} +{bonus}, best rule {rule}", flush=True)
                for label, players, rules in (
                    ("planner/rule vs instinct/rule", (PLANNER, INSTINCT), (rule, rule)),
                    ("planner/rule vs instinct/random", (PLANNER, INSTINCT), (rule, "random")),
                    ("instinct mirror, both rule", (INSTINCT, INSTINCT), (rule, rule)),
                    ("planner mirror, both rule", (PLANNER, PLANNER), (rule, rule)),
                ):
                    win, first, ko, shots = rules_match(pool, players, rules, life, bonus, n, 31)
                    print(f"  {label:<32} win {win:.3f} first {first:.3f} KO {ko:.2f} shots {shots:.1f}", flush=True)
