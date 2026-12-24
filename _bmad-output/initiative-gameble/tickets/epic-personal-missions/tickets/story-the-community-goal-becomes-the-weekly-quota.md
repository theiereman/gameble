---
id: 1
type: story
title: "The community goal becomes the weekly quota"
parent: epic-personal-missions
covers: [E65-REQ-17, E65-REQ-18]
context: [_bmad-output/initiative-gameble/spec-gameble/personal-missions.md, _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, docs/design-system.md]
after: []
refined: true
hitl: false
risk: low
---

# The community goal becomes the weekly quota

## Description

Every screen names the community goal "Quota de la semaine" and its reward "capsule de quota", so that "mission" is free for the player's own. The Daily Pixel panel shortens to one line once the game is found.

## Requirements

- **E65-REQ-17 — Quota:** The interface shall name the community goal "Quota de la semaine" and its reward "capsule de quota", in French and English, everywhere it appears.
- **E65-REQ-17 — Quota panel:** The hub's quota panel shall read "Ouvrez <target> capsules ensemble." and "Récompense : capsule de quota".
- **E65-REQ-17 — Quota met:** WHEN the week's target is reached, the hub's quota panel shall read "Atteint".
- **E65-REQ-17 — Reward notice:** WHEN a player collects the quota capsule, the game shall show the notice "Quota atteint".
- **E65-REQ-17 — Refusals:** IF the quota capsule cannot be collected, THEN the refusal shall say "capsule de quota" or "quota de la semaine".
- **E65-REQ-18 — Daily Pixel panel:** WHEN the game is found and its capsule collected, the Daily Pixel panel shall show the squares and "Capsule Pixel gagnée" on one line.
- **E65-REQ-18 — Capsule to collect:** WHILE the Pixel capsule waits to be collected, the Daily Pixel panel shall show the squares and "Récupérer" on one line.

## Invariants & Boundaries

- Must not change: the rules, target, odds, contributions and collection of the community goal; its code names, stored data, URLs and bell keys.
- Must not change: the hub's order, the daily capsule's panel and the canister's art; the Missions panel comes with story 2.
- Must not change: "mission" where it names the Brotherhood's own purpose (landing hero and its marker, the "Comment ça marche" subtitle of the landing, the Direction's line on the Brotherhood's mission).
- Must not change: the quota panel's line on last week's result, except its wording.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E65-REQ-17, whole interface | Every fr and en string | "Mission" names only the Brotherhood's purpose and the Daily Pixel's pre-launch line; none names the community goal; no "capsule rare", "capsule de récompense", "objectif communautaire", "objectif de la semaine", "rare capsule" or "reward capsule" is left | Search of the locale files, read by hand |
| E65-REQ-17, panel | Hub, week in progress, then target reached | "Quota de la semaine", its line and reward; then "Atteint" | Controller test, fr and en |
| E65-REQ-17, last week | A missed week before this one | "Semaine dernière : <figures>, manqué" | Controller test |
| E65-REQ-17, collection | A contributor collects | Notice "Quota atteint", one capsule in the special reserve | Controller test |
| E65-REQ-17, refusals | Second collection; no season published | Refusals naming the "capsule de quota"; nothing granted | Controller test |
| E65-REQ-17, bell | Quota in progress, met, capsule waiting | The three lines read "quota" and still open the hub's panel | Controller test |
| E65-REQ-17, capsule screen | A quota capsule opens | Band "CAPSULE DE QUOTA", canister label "QUOTA" | Regenerated page fixture |
| E65-REQ-17, luck detail | A week with one opened quota capsule | "1 de quota" | Component or controller test |
| E65-REQ-18, found and collected | Found in 3 attempts | Squares and "Capsule Pixel gagnée" on one line, no "dans vos capsules spéciales" | Controller test, then the panel compared with the mockup |
| E65-REQ-18, to collect | Found, not collected | "Capsule prête", squares and "Récupérer" on one line, named "Récupérer la capsule Pixel"; after five misses, named "Récupérer la capsule de consolation" | Controller test |
| E65-REQ-18, failed | Five misses, consolation collected | Squares and "Capsule de consolation" on one line | Controller test |

Verify: In French then in English, open the hub, the bell, a quota capsule, the luck detail, How it works, the landing, the legal page and the account deletion: all say quota. Find the day's game: the Daily Pixel panel matches the mockup at 340px and on a phone.

## References

- parent — _bmad-output/initiative-gameble/tickets/epic-personal-missions/epic-personal-missions.md, section Requirements
- spec — _bmad-output/initiative-gameble/spec-gameble/personal-missions.md, section Names
- design — https://claude.ai/artifact/QmAyvE6hDdzCpTJ9fwFhcB (desktop hub: quota panel; Daily Pixel panel; its four states)
- design — _bmad-output/initiative-gameble/ux-gameble/EXPERIENCE.md, sections Copy deck (Weekly quota, Quota reward notice, Special capsules, Score detail, Bell, Landing) and Hub
- design — _bmad-output/initiative-gameble/ux-gameble/DESIGN.md, sections Weekly quota panel, Special capsules, Daily Pixel (Hub panel)

## Notes

- Decision (author, 2026-12-23): texts the copy deck does not hold, French then English:
  - How it works, title: "Le quota de la semaine" / "The weekly quota"; week: "Chaque semaine, pendant sept jours à partir du <time>, tous les joueurs remplissent ensemble un même quota." / "Every week, for seven days from <time>, all players fill one quota together."; reward: "Si le quota est atteint, chaque joueur qui y a contribué gagne une capsule de quota : …" / "When the quota is met, every player who contributed earns a quota capsule: …"; odds: "La capsule de quota :" and "Capsule de quota" / "The quota capsule:" and "Quota capsule".
  - Refusals: "La Confrérie n'a pas atteint le quota de la semaine.", "Vous n'avez pas participé au quota de la semaine.", "Vous avez déjà récupéré cette capsule de quota.", "Aucune capsule de quota ne vous attend pour cette semaine.", and the no-season line ending "pour votre capsule de quota." / the same with "weekly quota" and "quota capsule".
  - Legal page and account deletion: "récompenses du quota de la semaine", "contributions au quota de la semaine" / "weekly quota rewards", "contributions to the weekly quota".
  - Quota panel: "Chances de la capsule de quota" and "Récupérer la capsule de quota" / "Drop chances of the quota capsule" and "Collect the quota capsule".
  - Canister label: "QUOTA" in both languages, in place of "OBJECTIF" / "GOAL".
- Decision (author, 2026-12-23): the Direction's three lines on the community goal say quota too: "Les quotas communautaires témoignent de la capacité de nos membres à unir leurs efforts. …" / "Community quotas demonstrate …"; "Lorsque le quota de la semaine est atteint, …" / "When the weekly quota is met, …"; "… œuvrent ensemble au même quota." / "… work together toward the same quota."
- Decision (author, 2026-12-23): the legal page's update date moves to the release day, since its text changes; nothing new is collected.
- Decision (author, 2026-12-23): a referral's capsule shares the quota capsule's kind, so it reads "capsule de quota" too, as it reads "Récompense de mission" today. Its own name is a separate ticket, _bmad-output/backlog/bug-a-referral-capsule-is-called-a-quota-capsule.md.
- Note: the Daily Pixel's pre-launch line ("votre nouvelle mission du jour") shows only while a launch date is set in the future; it is left as is.
- Note: published release notes, roadmap entries and announcements live in the database and keep their old wording.
