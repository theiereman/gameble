# The author's tastes on the Brotherhood's voice

Notes from the comments on the pilot (16 December 2026). Used as a filter for the full library.

## What works
- One idea, one punchline, understood on first read: "simple and effective".
- The Brotherhood making itself ridiculous (an absurd reorganization, a questionnaire whose answer is already ticked, a Reception service merged with the Departures unit).
- The concrete visual detail that makes the punchline (the statement where only the streak line is struck out).
- FAMILY: a facade of concern that contains the demand, subtlety, the tone of an employer playing at family (the withheld welcome gift, the dinner where the player is discussed, the subject avoided without being named).

## What does not work
- Promising a change to a mechanic that does not exist (raised target, bonus paid, threshold changed).
- Confusing gags: the copy gag, "lucky capsule" (luck belongs to the player, never to a capsule), sentences that need a second read.
- Convoluted or odd phrasing ([a chair that is "kept" for the player], [a phrase saying the player would do better with fewer capsules]); use short sentences with a single idea.
- A romantic or intimate tone in FAMILY ([a "we were thinking of you" line], a light left on, not sleeping).
- Punchlines that come back: "agenda: any other business", "yesterday", the audit with a secret subject, the agent nobody has ever seen. A specific punchline exists only once in the library.
- References to real company documents (company registration extract).

## Resulting rules
1. No real promise about a game mechanic that does not exist (raised target, changed threshold). The author's criterion: a fictional, intangible thing ("granted then withdrawn") is accepted; something the player might go looking for in the game is not. The 5 "to review" templates are kept, subject to collisions with real features (see below).
2. Immediate understanding, one idea per sentence.
3. FAMILY = an employer playing at family, never a suitor.
4. Each specific punchline appears only once; a mechanism is not repeated for the same player within 7 days (30 days for the audit), and at most one "audit" template per situation and per register.
5. Luck belongs to the player, not to objects.
6. No copy gag.

## Pilot status
Only the templates validated by the author were loaded into `config/locales/fr.yml` under `communications.personal.templates`; the rejected ones were dropped.

## The author's clarifications after checking the code
- An "onboarding target" is clearly different from the game's set goals: judgment is needed, no forbidden word. nouveau_joueur-D7 stays validated.
- An "access badge" is a fictional lore object, the site has no access control: nouveau_joueur-D12 stays.
- "Login streak" is kept for the templates, even though the real data is the daily bonus streak (nearly always equivalent); plain login can be tracked later.
- The voice already exists in the game (the Direction, the Management Committee, promotions, reorganizations, the Flukeometer): reuse it.

## Library review
- retour_apres_absence D12 ([a notice that any claim about the absence is to be filed]): judged "too obvious and simplistic" -> a too-predictable punchline is a defect, even if it is understood on first read.
- FAMILY: never write the word "family" in the text; use "Brotherhood" instead ([the Brotherhood's photo], [news from the Brotherhood]). The register keeps the tone of an employer playing at family, but the word stays "Brotherhood".
- serie_longue D5 ([a notice that no congratulation template existed]): "really very funny" -> model to imitate: the Brotherhood is caught off guard by a procedure that does not exist for this case.
