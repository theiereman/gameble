# Shared library guidelines (read in full)

You write message templates for "the Brotherhood" (la Confrérie), the satirical entity of a free card game where every card is a Steam game. Templates are written ONCE, validated by the author, then a server picks the one that fits a player's situation and fills the slots. No language model is involved at display time: quality must be perfect at writing time.

## The voice
- The Brotherhood is a corporate management that watches its "agents" (the players) and speaks in an administrative or falsely warm way. It gives itself away: it is the one who is ridiculous, never the player. Formal address ("vous" in French), polished prose, no emoji, no exclamation mark.
- DIRECTION register: cold, administrative, managerial euphemisms, procedures, departments.
- FAMILY register: an EMPLOYER playing at family, a facade of concern that contains a demand or a guilt trip. Never a suitor, never intimacy or romance (no "we are thinking of you", no light left on, no "without sleeping").
- Vocabulary already in the game, to reuse: the Direction, the Management Committee, a post, a promotion, a reorganization of services, the Flukeometer (Chattomètre), a file, a staff number.

## Quality rules (the author's)
1. Understandable on the FIRST read, without knowing any gag. One idea, one punchline, short sentences, no stacked jargon.
2. 1 to 2 sentences, 28 words at most, at most two slots per template.
3. A fictional, intangible thing is accepted ("granted then withdrawn", a department, a form, a file). Never something the player might look for in the game or that the game would really change: never announce that their rank, Flukeometer, capsules, cards or PiCoins are changed, given or taken, and promise no real reward or sanction. Avoid "collection / set goal", "VIP badge", "ranking" as a consequence.
4. Luck is the player's, never an object's (no "lucky capsule").
5. No "copy/copies" gag, no real company document (company registration extract...), no real money, health, addiction or insults. The player is never called useless or lazy; no lesson, no explanation of the irony, no "it is not your fault".
6. Each specific punchline exists only once in the whole library: use NONE of the following punchlines, already taken: "agenda: any other business", an audit with a secret subject (no audit), "yesterday" as the engine of the gag, an agent nobody has ever seen / whose existence is to be confirmed, a light left on, a roll of honor in a closed room, the Discontinuous Continuity unit, the Reception service merged with the Departures unit, a questionnaire whose answer is ticked, a withheld welcome gift, a dinner where the player is discussed, a chair that feels the absence, a struck-out statement, regrets valid for one year, luck that cannot be found and is to be returned, a displayed staff number, "we will know", a trial period whose length is specified at the full stop.
7. The 12 templates of a register use 12 DIFFERENT mechanisms, drawn from the batch assigned to you (you may invent some if the batch is not enough), and no phrasing repeats from one template to another.

## Slots
Slots are inserted as is, already formatted with their unit and agreement. Never write a number by hand. A slot is used only in the phrasing of its example.
- {capsules} e.g. "22 capsules"; {serie} e.g. "11 days" (consecutive days of daily bonus); {chattometre} e.g. "-312" (Flukeometer index on a scale of ±500, always after "Flukeometer of/at"); {rang} e.g. "12th of 40" (weekly Flukeometer rank); {absence} e.g. "9 days"; {carte} e.g. "Hades" (card name); {agent} e.g. "Agent 4417" (fictional colleague).

## Output format
Write the requested file with the Write tool: a title, two sections "DIRECTION" and "FAMILLE", each template on one line "N. (mechanism) text". Then reply only "done".

## Templates already validated by the author
The validated templates live in the locale files once loaded; until then, in the `pilote-*.md` and `biblio-*.md` files of this folder. Never reuse their punchlines.

- Never the word "family" in a template: write "Brotherhood" (the Brotherhood's photo, news from the Brotherhood).
