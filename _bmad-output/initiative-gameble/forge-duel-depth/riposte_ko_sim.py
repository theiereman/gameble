"""How often does a duel end on the shooter's own riposte, and which riposte keeps skill without it?

Budget 120, decks strongest first, production collections. Two thinking players (rollout planners
that play 32 endings of every option and keep the shot that wins most, never seeing the hidden queue)
give the feel: own-riposte KOs, KO, shots, first shooter. Skill is the same planner against "safe
instinct", who never takes a shot showing 'Raté : K.-O.' when another exists, then the highest chance,
the most damage, the smallest riposte. Variants:
  full     the target strikes the shooter's life for its whole ATQ; can end the duel
  spare    same, but a riposte leaves the shooter at 1 life at worst
  overflow the target strikes the shooter's life for max(0, its ATQ − the shooting card's DEF)
  card     no life loss: the target destroys the shooter's next front card when its ATQ beats that card's DEF

  python3 riposte_ko_sim.py catalog.csv holdings.csv
"""
import random
import sys
from multiprocessing import Pool

import variants_sim as vs
from budget_sim import load, newcomer
from order_sim import RULES

BUDGET = 120


def next_front(hand, i):
    rest = hand[:i] + hand[i + 1:]
    return rest[0] if rest else None


def riposte_of(rule, target, card, me, i):
    if rule == "full" or rule == "spare":
        return target[0]
    if rule == "overflow":
        return max(0, target[0] - card[1])
    nxt = next_front(me.hand, i)
    return int(nxt is not None and target[0] > nxt[1])


def lethal(v, me, rip):
    return v["riposte"] in ("full", "overflow") and rip >= me.life


def options(me, opp, v):
    out = []
    exposed = not opp.hand and not opp.queue
    for i, card in enumerate(me.hand):
        a = card[0]
        if exposed:
            out.append((i, None, 1.0, a, 0))
        else:
            for j, target in enumerate(opp.hand[:vs.FRONT]):
                out.append((i, j, a / (a + target[1]), max(0, a - target[1]),
                            riposte_of(v["riposte"], target, card, me, i)))
    return out


def safe_instinct(me, opp, v, rng):
    return max(options(me, opp, v), key=lambda m: (not lethal(v, me, m[4]), m[2], m[3], -m[4], rng.random()))


def shoot(me, opp, move, v, rng):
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
        if v["riposte"] == "card":
            me.hand.pop(0)
        else:
            me.life -= rip
            if me.life <= 0:
                if v["riposte"] == "spare":
                    me.life = 1
                else:
                    return -1
    me.refill()
    return 0


def install():
    vs.options, vs.shoot, vs.instinct = options, shoot, safe_instinct


def play(decks, v, rng, first, chooser):
    sides = [vs.Side(decks[0], v["life"]), vs.Side(decks[1], v["life"])]
    sides[1 - first].life -= 2
    turn, shots = first, 0
    while True:
        me, opp = sides[turn], sides[1 - turn]
        if me.hand:
            result = shoot(me, opp, chooser(turn, me, opp, shots), v, rng)
            shots += 1
            if result:
                return (turn if result > 0 else 1 - turn), shots, result
        if not sides[0].hand and not sides[1].hand:
            return vs.on_life(sides), shots, 0
        turn = 1 - turn


def chunk(task):
    pool, v, mirror, seed, n = task
    install()
    rng = random.Random(seed)

    def chooser(turn, me, opp, shots):
        if turn == 0 or mirror:
            return vs.rollout_move(me, opp, shots, v, rng, pool)
        return safe_instinct(me, opp, v, rng)

    acc = dict(win=0.0, first=0.0, ko=0, rip=0, draw=0, shots=0, n=n)
    for g in range(n):
        first = g % 2
        decks = [rng.choice(rng.choice(pool)), rng.choice(rng.choice(pool))]
        w, s, result = play(decks, v, rng, first, chooser)
        acc["win"] += 1 if w == 0 else (0.5 if w is None else 0)
        acc["first"] += 0.5 if w is None else float(w == first)
        acc["ko"] += result != 0
        acc["rip"] += result < 0
        acc["draw"] += w is None
        acc["shots"] += s
    return acc


def strongest_pool(task):
    return [sorted(d, key=RULES["strongest_first"]) for d in vs.build_pool(task)]


def total(parts):
    out = {k: sum(p[k] for p in parts) for k in parts[0]}
    return {k: out[k] / out["n"] for k in out if k != "n"}


SETUPS = [("full", 14), ("spare", 14), ("spare", 12), ("spare", 10), ("overflow", 14), ("overflow", 12),
          ("card", 14), ("card", 12), ("card", 10)]

if __name__ == "__main__":
    by_tier, veterans, _ = load(sys.argv[1], sys.argv[2])
    rng = random.Random(1)
    collections = veterans + [newcomer(rng, by_tier) for _ in range(300)]
    skill_games = int(sys.argv[3]) if len(sys.argv) > 3 else 3600
    with Pool(12) as workers:
        pool = [d for d in workers.map(strongest_pool, [(c, BUDGET, "linear", 7) for c in collections]) if d]
        for rule, life in SETUPS:
            v = {"riposte": rule, "to_front": False, "life": life}
            f = total(workers.map(chunk, [(pool, v, True, 800 + k, skill_games // 12) for k in range(12)]))
            s = total(workers.map(chunk, [(pool, v, False, 700 + k, skill_games // 12) for k in range(12)]))
            print(f"  {rule:<8} life {life}/{life - 2} | two thinkers: first {f['first']:.3f} KO {f['ko']:.2f} "
                  f"own-riposte KO {f['rip']:.2f} draw {f['draw']:.3f} shots {f['shots']:.1f} "
                  f"| thinker vs safe instinct {s['win']:.3f}", flush=True)
