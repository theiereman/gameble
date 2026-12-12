// Runs niches.mjs or evolve.mjs over several settings and seeds, several at a time, and sums each setting up in one line.
// node catalogue_runs.mjs <niches|evolve> <settings, comma separated> [generations] [key=value ...]
//   SEEDS=10 (seeds 1 to 10, or SEEDS=11-20), JOBS=10 processes at once, FINAL=duels a meeting, OUT=folder of the raw outputs (default out/)
// Settings: synthetic (any pair, the study's decks), everypair (the catalogue's pairs, any number of copies), catalogue (one card a game,
// 25 times the local games), local (the local games once), owned40 (two sides, each its own 40 cards drawn from packs), pairs40 (the
// same with any number of copies of a pair held), owned300v40 (two sizes; 0 is the whole catalogue), and any of them with +daily30
// (30 days of the two daily packs on top) or +stored (the local rows' values instead of the derived ones).
import { spawn } from 'node:child_process';
import fs from 'node:fs';

const HERE = new URL('.', import.meta.url).pathname, [script, list, generations = '30', ...rules] = process.argv.slice(2);
const [first, last] = (process.env.SEEDS || '10').includes('-') ? process.env.SEEDS.split('-').map(Number) : [1, Number(process.env.SEEDS || 10)];
const JOBS = Number(process.env.JOBS || 10), OUT = process.env.OUT || HERE + 'out/', CARDS = HERE + 'catalogue_pairs.json';
if (!rules.length) rules.push('shuffle=true', 'energy=22,22,23,23', 'defMul=2', 'life=40');
fs.mkdirSync(OUT, { recursive: true });

function envOf(setting) {
  const [name, ...extras] = setting.split('+'), env = {};
  const sized = name.match(/^(owned|pairs)(\d+)(?:v(\d+))?$/);
  if (name === 'everypair') Object.assign(env, { CARDS, COPIES: 'any' });
  else if (name === 'catalogue') Object.assign(env, { CARDS, SCALE: '25' });
  else if (name === 'local') Object.assign(env, { CARDS });
  else if (sized) Object.assign(env, { CARDS, SCALE: '25', OWNED: sized[3] ? `${sized[2]},${sized[3]}` : sized[2] }, sized[1] === 'pairs' ? { COPIES: 'any' } : {});
  else if (name !== 'synthetic') throw new Error('unknown setting ' + setting);
  for (const extra of extras) { if (extra === 'stored') env.READING = 'stored'; else if (extra.startsWith('daily')) env.DAILY = extra.slice(5); else throw new Error('unknown extra ' + extra); }
  return env;
}
const available = () => Number(fs.readFileSync('/proc/meminfo', 'utf8').match(/MemAvailable:\s+(\d+)/)[1]) / 1048576;
const sleep = (ms) => new Promise((done) => setTimeout(done, ms));
function run(setting, seed) {
  return new Promise((done) => {
    const child = spawn(process.execPath, [HERE + script + '.mjs', generations, ...rules], { env: { ...process.env, ...envOf(setting), SEED: String(seed), JSON_RESULT: '1' } });
    let text = '';
    child.stdout.on('data', (d) => { text += d; }); child.stderr.on('data', (d) => { text += d; });
    child.on('close', () => done({ setting, seed, text }));
  });
}
const jobs = list.split(',').flatMap((setting) => Array.from({ length: last - first + 1 }, (_, i) => [setting, first + i]));
const results = [];
let next = 0;
await Promise.all(Array.from({ length: JOBS }, async () => {
  while (next < jobs.length) {
    const [setting, seed] = jobs[next++];
    while (available() < 2) await sleep(5000); // gigabytes: wait rather than push the machine into swap
    results.push(await run(setting, seed));
  }
}));

const mean = (v) => v.reduce((s, x) => s + x, 0) / v.length, sd = (v) => Math.sqrt(mean(v.map((x) => (x - mean(v)) ** 2)) * v.length / Math.max(1, v.length - 1));
const p = (x) => (100 * x).toFixed(0), p1 = (x) => (100 * x).toFixed(1);
console.log(`${script} ${generations} ${rules.join(' ')}; seeds ${first} to ${last}${process.env.FINAL ? '; FINAL=' + process.env.FINAL : ''}`);
for (const setting of list.split(',')) {
  const runs = results.filter((r) => r.setting === setting).sort((a, b) => a.seed - b.seed);
  fs.writeFileSync(`${OUT}${script}-${setting}-g${generations}-seeds${first}-${last}${rules.join('').replace(/[^a-z0-9.]/gi, '') === 'shuffletrueenergy22222323defMul2life40' ? '' : '-' + rules.join('_').replace(/[^a-z0-9._]/gi, '')}.txt`, runs.map((r) => `##### ${setting} SEED=${r.seed}\n${r.text}`).join('\n'));
  const got = runs.map((r) => { const line = r.text.split('\n').find((l) => l.startsWith('RESULT ')); return line ? JSON.parse(line.slice(7)) : null; }).filter(Boolean);
  if (got.length < runs.length) console.log(`${setting}: ${runs.length - got.length} run(s) gave no result`);
  if (!got.length) continue;
  const duels = got.reduce((s, r) => s + r.games, 0);
  if (script === 'niches') {
    const sides = got[0].sides.length, apart = sides === 2 && /v/.test(setting.split('+')[0]);
    const groups = apart ? [0, 1].map((k) => got.map((r) => r.sides[k])) : [got.flatMap((r) => r.sides)];
    console.log(`\n${setting}: ${got.length} seeds, ${duels} duels between champions; KO ${p(mean(got.map((r) => r.ko)))} % (${p(Math.min(...got.map((r) => r.ko)))}-${p(Math.max(...got.map((r) => r.ko)))}), ${mean(got.map((r) => r.turns)).toFixed(2)} turns; most one-sided meeting ${p(mean(got.map((r) => r.onesided)))}-${100 - p(mean(got.map((r) => r.onesided)))} on average, ${p(Math.max(...got.map((r) => r.onesided)))}-${100 - p(Math.max(...got.map((r) => r.onesided)))} at worst; between styles in the meta ${p(mean(got.map((r) => r.onesidedNear)))}-${100 - p(mean(got.map((r) => r.onesidedNear)))} on average, ${p(Math.max(...got.map((r) => r.onesidedNear)))}-${100 - p(Math.max(...got.map((r) => r.onesidedNear)))} at worst`);
    groups.forEach((group, k) => {
      const share = Array.from({ length: 7 }, (_, s) => mean(group.map((g) => { const at = g.styles.indexOf([10, 15, 20, 25, 30, 35, 40][s]); return at < 0 ? 0 : g.mix[at]; })));
      const inMeta = Array.from({ length: 7 }, (_, s) => group.filter((g) => { const at = g.styles.indexOf([10, 15, 20, 25, 30, 35, 40][s]); return at >= 0 && g.versus[at] >= (sides === 1 ? 0.45 : g.par - 0.05); }).length);
      console.log(`  ${apart ? 'side ' + (k + 1) + ': ' : ''}styles in the meta ${mean(group.map((g) => g.near)).toFixed(1)} of 7 (${group.map((g) => g.near).join(' ')}); fielded ${mean(group.map((g) => g.fielded)).toFixed(1)}${sides === 2 ? `; the mix wins ${p1(mean(group.map((g) => g.par)))} % (sd ${p1(sd(group.map((g) => g.par)))}, ${p(Math.min(...group.map((g) => g.par)))}-${p(Math.max(...group.map((g) => g.par)))})` : ''}`);
      console.log(`    by style, ATQ 80 to 50: in the meta ${inMeta.join(' ')} times of ${group.length}; mean share ${share.map(p).join(' / ')}`);
    });
  } else {
    const values = got.map((r) => r.value);
    console.log(`\n${setting}: ${got.length} seeds, ${duels} duels between the decks found; KO ${p(mean(got.map((r) => r.ko)))} % (${p(Math.min(...got.map((r) => r.ko)))}-${p(Math.max(...got.map((r) => r.ko)))}), ${mean(got.map((r) => r.turns)).toFixed(2)} turns${got[0].pools.length === 2 ? `; side 1 wins ${p1(mean(values))} % (sd ${p1(sd(values))}, ${p(Math.min(...values))}-${p(Math.max(...values))}; each seed ${values.map(p).join(' ')})` : ''}`);
    got[0].tops.forEach((_, k) => {
      const tag = got[0].tops.length === 2 ? 'side ' + (k + 1) + ' ' : '', def = (shape) => Number(shape.split(' ')[3]);
      // the share of the mix by DEF total: attack up to 17, mixed 18 to 32, walls from 33
      const weight = (from, to) => mean(got.map((r) => r.tops[k].top.filter((d) => def(d.shape) >= from && def(d.shape) <= to).reduce((s, d) => s + d.share, 0)));
      console.log(`  ${tag}decks holding 5 % or more of the mix: ${mean(got.map((r) => r.tops[k].top.length)).toFixed(1)} a seed; share of attack decks (DEF up to 17) ${p(weight(0, 17))} %, mixed (18-32) ${p(weight(18, 32))} %, walls (33 or more) ${p(weight(33, 99))} %`);
      console.log(`  ${tag}first deck of each seed: ${got.map((r) => r.tops[k].top[0] ? `${r.tops[k].top[0].shape} [${r.tops[k].top[0].deck}] ${p(r.tops[k].top[0].share)} %` : 'none').join('; ')}`);
      for (const name of [...new Set(got.flatMap((r) => r.tops[k].made.map((m) => m.name)))]) {
        const of = got.flatMap((r) => r.tops[k].made.filter((m) => m.name === name));
        console.log(`  ${tag}nearest deck to ${name}: ${p1(mean(of.map((m) => m.versus)))} % against the mix (${p(Math.min(...of.map((m) => m.versus)))}-${p(Math.max(...of.map((m) => m.versus)))}), mean share ${p(mean(of.map((m) => m.share)))} %; e.g. ${of[0].shape} [${of[0].deck}]`);
      }
    });
  }
}
