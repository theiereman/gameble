"""Parry loop: the attacker lays a card, the defender picks which hand card takes the shot.
Hit chance ATQ/(ATQ+DEF); a hit destroys the blocker and its overflow hits life.
keep_on_miss: the blocker survives a miss (else both cards are spent either way).
A defender with no card left is exposed: the shot hits life at 100% for ATQ."""
import random
import sys
from itertools import product

HAND, LOADOUT = 4, 8


def chance(a, d):
    return a / (a + d)


class Side:
    def __init__(self, loadout, life):
        self.queue, self.hand, self.life = list(loadout), [], life
        self.refill()

    def refill(self):
        while len(self.hand) < HAND and self.queue:
            self.hand.append(self.queue.pop(0))


def loadout(rng):
    return [(rng.randint(1, 10), rng.randint(1, 10)) for _ in range(LOADOUT)]


# attacker policies return a hand index; defender policies return a hand index given ATQ

def att_random(me, opp, rng, dfn):
    return rng.randrange(len(me.hand))


def def_random(me, a, rng):
    return rng.randrange(len(me.hand))


def att_instinct(me, opp, rng, dfn):
    return max(range(len(me.hand)), key=lambda i: (me.hand[i][0], rng.random()))


def def_instinct(me, a, rng):
    return max(range(len(me.hand)), key=lambda k: (me.hand[k][1], -me.hand[k][0], rng.random()))


def make_defender(v_atk, v_def):
    def p(me, a, rng):
        def loss(k):
            ka, kd = me.hand[k]
            c, dmg = chance(a, kd), max(0, a - kd)
            lethal = 100 if dmg >= me.life else 0
            return c * (dmg + lethal + v_atk * ka + v_def * kd) + rng.random() * 1e-6
        return min(range(len(me.hand)), key=loss)
    return p


def make_attacker(save, star, model_def):
    def p(me, opp, rng, dfn):
        def gain(i):
            a = me.hand[i][0]
            if not opp.hand:
                return a + (100 if a >= opp.life else 0)
            k = model_def(opp, a, rng)
            ka, kd = opp.hand[k]
            c, dmg = chance(a, kd), max(0, a - kd)
            return c * (dmg + (100 if dmg >= opp.life else 0) + star * ka) - save * a
        return max(range(len(me.hand)), key=lambda i: (gain(i), rng.random()))
    return p


def play(players, life, rng, first, keep_on_miss, bonus=0):
    sides = [Side(loadout(rng), life), Side(loadout(rng), life)]
    sides[1 - first].life += bonus
    turn, shots = first, 0
    while True:
        me, opp = sides[turn], sides[1 - turn]
        att, _ = players[turn]
        _, dfn = players[1 - turn]
        if me.hand:
            i = att(me, opp, rng, dfn)
            a, _ = me.hand.pop(i)
            shots += 1
            if not opp.hand:
                opp.life -= a
            else:
                k = dfn(opp, a, rng)
                kd = opp.hand[k][1]
                if rng.random() < chance(a, kd):
                    opp.life -= max(0, a - kd)
                    opp.hand.pop(k)
                elif not keep_on_miss:
                    opp.hand.pop(k)
                opp.refill()
            me.refill()
            if opp.life <= 0:
                return turn, shots, True
        if not sides[0].hand and not sides[1].hand:
            if sides[0].life == sides[1].life:
                return None, shots, False
            return (0 if sides[0].life > sides[1].life else 1), shots, False
        turn = 1 - turn


def match(pa, pb, life, n, seed, keep_on_miss, bonus=0):
    rng = random.Random(seed)
    w = fw = ko = sh = 0.0
    for g in range(n):
        first = g % 2
        r, s, k = play([pa, pb], life, rng, first, keep_on_miss, bonus)
        sh += s
        ko += k
        w += 1 if r == 0 else (0.5 if r is None else 0)
        fw += 1 if r == first else (0.5 if r is None else 0)
    return dict(win=w / n, first=fw / n, ko=ko / n, shots=sh / n)


if __name__ == "__main__":
    life = int(sys.argv[1]) if len(sys.argv) > 1 else 15
    instinct = (att_instinct, def_instinct)
    rnd = (att_random, def_random)
    for keep in (True, False):
        best = None
        for va, vd, save, star in product([0, 0.5, 1.0], [0, 0.5, 1.0], [0, 0.25, 0.5], [0, 0.5, 1.0]):
            dfn = make_defender(va, vd)
            sk = (make_attacker(save, star, def_instinct), dfn)
            r = match(sk, instinct, life, 1500, 7, keep)
            if not best or r["win"] > best[0]:
                best = (r["win"], (va, vd, save, star))
        va, vd, save, star = best[1]
        dfn = make_defender(va, vd)
        sk = (make_attacker(save, star, def_instinct), dfn)
        sk_mirror = (make_attacker(save, star, dfn), dfn)
        a = match(sk, instinct, life, 6000, 11, keep)
        b = match(instinct, rnd, life, 6000, 11, keep)
        c = match(instinct, instinct, life, 6000, 11, keep)
        e = match(sk_mirror, sk_mirror, life, 6000, 11, keep)
        label = "blocker survives a miss" if keep else "both cards spent"
        print(f"[{label}] life {life} params {best[1]}")
        print(f"  skilled vs instinct {a['win']:.3f} | instinct vs random {b['win']:.3f}")
        print(f"  instinct mirror: first attacker {c['first']:.3f} KO {c['ko']:.2f} shots {c['shots']:.1f}")
        print(f"  skilled mirror:  first attacker {e['first']:.3f} KO {e['ko']:.2f} shots {e['shots']:.1f}")
