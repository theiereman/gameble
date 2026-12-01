"""Casual duel core simulation: aiming loop, destroy on hit, overflow to life.

Cards: ATQ, DEF deciles 1-10. Hit chance ATQ/(ATQ+DEF). Hit destroys the target,
overflow max(0, ATQ-DEF) hits life. Shooter's card is spent. Ordered queue refills
hands of 4. A player with no card left is exposed: shots hit life at 100% for ATQ.
"""
import random
import sys
from itertools import product

HAND = 4
LOADOUT = 8


def chance(a, d):
    return a / (a + d)


def random_loadout(rng):
    return [(rng.randint(1, 10), rng.randint(1, 10)) for _ in range(LOADOUT)]


class Side:
    def __init__(self, loadout, life):
        self.queue = list(loadout)
        self.hand = []
        self.life = life
        self.refill()

    def refill(self):
        while len(self.hand) < HAND and self.queue:
            self.hand.append(self.queue.pop(0))

    def exposed(self):
        return not self.hand and not self.queue

    def cards_left(self):
        return len(self.hand) + len(self.queue)


def moves(me, opp):
    """Yield (attacker index, target index or None, chance, life damage)."""
    for i, (a, _) in enumerate(me.hand):
        if opp.exposed():
            yield i, None, 1.0, a
        else:
            for j, (_, d) in enumerate(opp.hand):
                yield i, j, chance(a, d), max(0, a - d)


# --- policies -------------------------------------------------------------

def p_random(me, opp, rng):
    return rng.choice(list(moves(me, opp)))


def p_instinct(me, opp, rng):
    return max(moves(me, opp), key=lambda m: (m[2], m[3], rng.random()))


def p_greedy(me, opp, rng):
    return max(moves(me, opp), key=lambda m: (m[2] * m[3], m[2], rng.random()))


def make_skilled(kill_w, star_w, shield_w):
    def p(me, opp, rng):
        best, best_score = None, -1e9
        for m in moves(me, opp):
            i, j, c, dmg = m
            lethal = dmg >= opp.life
            score = c * (dmg + (100 if lethal else 0))
            if j is not None:
                ta, td = opp.hand[j]
                score += c * star_w * ta  # removing a threat
            # my hand after spending card i: the opponent will hit my weakest shield
            rest = [card for k, card in enumerate(me.hand) if k != i]
            if rest and not opp.exposed():
                opp_best = max(
                    chance(oa, d) * (max(0, oa - d) + kill_w * (1 if max(0, oa - d) >= me.life else 0))
                    for oa, _ in opp.hand for _, d in rest
                )
                score -= shield_w * opp_best
            score += rng.random() * 1e-6
            if score > best_score:
                best, best_score = m, score
        return best
    return p


# --- game -----------------------------------------------------------------

def play(load_a, load_b, pol_a, pol_b, life, rng, first=None, second_bonus=0):
    sides = [Side(load_a, life), Side(load_b, life)]
    pols = [pol_a, pol_b]
    turn = rng.randrange(2) if first is None else first
    sides[1 - turn].life += second_bonus
    shots = 0
    while True:
        me, opp = sides[turn], sides[1 - turn]
        if me.hand:
            i, j, c, dmg = pols[turn](me, opp, rng)
            me.hand.pop(i)
            shots += 1
            if rng.random() < c:
                opp.life -= dmg
                if j is not None:
                    opp.hand.pop(j)
                    opp.refill()
            me.refill()
            if opp.life <= 0:
                return turn, shots, True, first_of(turn, turn)
        if not sides[0].hand and not sides[1].hand:
            if sides[0].life == sides[1].life:
                return None, shots, False, None
            return (0 if sides[0].life > sides[1].life else 1), shots, False, None
        turn = 1 - turn


def first_of(a, b):
    return None


def match(pol_a, pol_b, life, n, seed=1, second_bonus=0):
    rng = random.Random(seed)
    wins = draws = ko = shots = first_wins = decided = 0
    for g in range(n):
        la, lb = random_loadout(rng), random_loadout(rng)
        first = rng.randrange(2)
        w, s, k, _ = play(la, lb, pol_a, pol_b, life, rng, first, second_bonus)
        shots += s
        ko += k
        if w is None:
            draws += 1
        else:
            decided += 1
            wins += (w == 0)
            first_wins += (w == first)
    return dict(
        win=(wins + draws / 2) / n,
        draw=draws / n,
        ko=ko / n,
        shots=shots / n,
        first=(first_wins + draws / 2) / n,
    )


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "all"
    N = 6000
    pols = {"random": p_random, "instinct": p_instinct, "greedy": p_greedy}
    if mode in ("search", "all"):
        best = None
        for kw, sw, shw in product([0, 5, 20], [0, 0.3, 0.6, 1.0], [0, 0.5, 1.0]):
            r = match(make_skilled(kw, sw, shw), p_instinct, 15, 3000, seed=7)
            if not best or r["win"] > best[0]:
                best = (r["win"], (kw, sw, shw))
        print("best skilled params vs instinct (life 15):", best)
        skilled = make_skilled(*best[1])
        pols["skilled"] = skilled
    for life in (10, 15, 20, 25):
        print(f"\n== life {life}")
        for a, b in [("skilled", "instinct"), ("skilled", "random"), ("greedy", "instinct"),
                     ("instinct", "random"), ("instinct", "instinct"), ("skilled", "skilled")]:
            if a not in pols:
                continue
            r = match(pols[a], pols[b], life, N, seed=11)
            print(f"{a:>8} vs {b:<8} win {r['win']:.3f} draw {r['draw']:.3f} "
                  f"KO {r['ko']:.2f} shots {r['shots']:.1f} first-shooter {r['first']:.3f}")
