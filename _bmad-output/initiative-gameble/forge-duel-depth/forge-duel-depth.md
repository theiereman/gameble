# Duel depth on real decks

Hardened 2026-12-01. Replaces the duel core of `../forge-casual-duel/forge-casual-duel.md` (budget, life, seat compensation, the skill targets); its other locks stand.

## Locked

- **Damped riposte.** A missed shot costs the shooter max(0, target ATQ − shooting card DEF) life, the mirror of a hit's damage. The target shows it before the shot ("Raté : −3") beside the hit chance and damage, with a "Raté : K.-O." badge when it would end the duel. The shown hit chance is unchanged.
- **Life:** first shooter 12, second 10.
- **Budget 120**, a card costing ATQ + DEF. A collection brings choice, not strength: a 150-pull newcomer meets a veteran at about 50 %. The forge's 40 % newcomer target is dropped.
- **Game-made decks stay shields first.**
- **Skill is measured between players who think and want to win** (rollout planners), never against a naive instinct alone.

## Measured

Production collections, budget 120, two rollout planners, 3,600 duels per figure (`riposte_ko_sim.py`, `skip_sim.py`, `verify_sim.py`):
- a planner beats a safe instinct 62.6 % (target 60-70 %);
- KO 58 %, 10.1 shots, draws 1.8 %;
- first shooter 50.9 %;
- about 1 duel in 7 is lost on one's own riposte (accepted);
- recipes within 48-52.5 % of each other;
- newcomer against veteran 50.8 %;
- order weighs 2-3 points: the skill lives in the shot.

## Rejected

- **Numbers only** (convex cost, cost by the larger of ATQ and DEF): skill 50-58 %.
- **Full riposte** (the target's whole ATQ): with every front card at ATQ 10, 74 % of duels between thinkers end on the shooter's own riposte.
- **Riposte that leaves 1 life:** skill 56.5-57 %.
- **Half riposte:** skill 54-58 %.
- **Shooter moving to its own front:** 13.5-15 shots.
- **Riposte that destroys the next front card:** KO 32-51 %, first shooter 53-55 %.
- **Lose a turn on a miss (XCOM):**
  - on every miss: skill 59 %, first shooter 57 %;
  - only against a stronger target: KO 25-33 %, first shooter 53.5-56 %.
- **Strongest first as default order:** 47-49 % against shields first.

## Open

- Whether players find the riposte fair and fun. Measure it in the beta, starting with the share of duels lost on one's own riposte.
- On timeout, the game plays the safe instinct shot: it never takes a shot showing "Raté : K.-O." when another exists.
- The figures come from a 32-ending planner; strong human play may land elsewhere.
