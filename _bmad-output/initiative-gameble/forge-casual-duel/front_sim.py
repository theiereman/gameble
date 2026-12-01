"""Does limiting targets to the opponent's front cards create skill? Heuristic planner
with an extra 'save the strong card' term, searched against the instinct player."""
import random
import sys
from itertools import product
import duel_sim as d

def run(front, life, n, seed, params=None):
    def moves(me, opp):
        for i, (a, _) in enumerate(me.hand):
            if opp.exposed():
                yield i, None, 1.0, a
            else:
                for j, (_, df) in enumerate(opp.hand[:front]):
                    yield i, j, d.chance(a, df), max(0, a - df)
    d.moves = moves
    def instinct(me, opp, rng):
        return max(moves(me, opp), key=lambda m: (m[2], m[3], rng.random()))
    def skilled_of(save, star, shield):
        def p(me, opp, rng):
            best, bs = None, -1e9
            for m in moves(me, opp):
                i, j, c, dmg = m
                a = me.hand[i][0]
                s = c * (dmg + (100 if dmg >= opp.life else 0)) - save * a
                if j is not None:
                    s += c * star * opp.hand[j][0]
                rest = [x for k, x in enumerate(me.hand) if k != i][:front]
                if rest and not opp.exposed():
                    s -= shield * max(d.chance(oa, df) * max(0, oa - df) for oa, _ in opp.hand for _, df in rest)
                s += rng.random() * 1e-6
                if s > bs:
                    best, bs = m, s
            return best
        return p
    if params is None:
        best = None
        for p in product([0, 0.1, 0.25, 0.5], [0, 0.5, 1.0, 2.0], [0, 0.5, 1.0]):
            r = d.match(skilled_of(*p), instinct, life, 2000, seed=7)
            if not best or r["win"] > best[0]:
                best = (r["win"], p)
        params = best[1]
    sk = skilled_of(*params)
    a = d.match(sk, instinct, life, n, seed=seed)
    b = d.match(instinct, instinct, life, n, seed=seed)
    c = d.match(sk, sk, life, n, seed=seed)
    print(f"front {front} life {life} params {params}: skilled vs instinct {a['win']:.3f} | "
          f"inst-inst first {b['first']:.3f} KO {b['ko']:.2f} shots {b['shots']:.1f} | "
          f"sk-sk first {c['first']:.3f} KO {c['ko']:.2f} shots {c['shots']:.1f}")

if __name__ == "__main__":
    for front in (4, 2, 1):
        run(front, 15, 6000, 11)
