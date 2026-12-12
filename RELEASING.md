# Releasing gameble

How a change on `develop` reaches https://gameble.net. One rule runs through all of it: **the image built and tested for a release candidate is the image production runs.** Production never builds anything: it pulls the image staging already ran and checked.

```
develop ──●──●──●────────●──●──▶
              │           │
        v1.0.0-rc.1   v1.0.0-rc.2      pre-releases: full CI, then staging
              ✗ bug       ✓ accepted
                          │
                       production      deployed: same commit, same image
                          │
main ─────────────────────●            then fast-forwarded to the candidate's commit
                          │
                       v1.0.0          then the release is published on it
```

| Step | Who | Where | What happens |
|---|---|---|---|
| 1. Cut a candidate | you | GitHub release, pre-release, on `develop` | full CI, build, staging deploy, Discord |
| 2. Accept it | you | https://test.gameble.net | the checklist below |
| 3. Promote it | you | GitHub Actions, **Run workflow** from the candidate's tag, or `bin/promote` | the production run starts on the candidate |
| 4. Approve production | you | GitHub Actions, one click | production deploy, Discord, then `main` moves to the candidate and release `vX.Y.Z` is published |

## Versions

Versions follow [Semantic Versioning](https://semver.org): `vMAJOR.MINOR.PATCH`.

- **Candidate**: `vX.Y.Z-rc.N`, a GitHub **pre-release** whose tag is on `develop`. `N` starts at 1 and grows with each new candidate of the same version.
- **Release**: `vX.Y.Z`, a GitHub release marked **Latest**, tagged on the exact commit of the accepted candidate once production runs it. It is never tagged on any other commit, and a candidate whose production run failed or was rejected leaves no release behind.
- Which number goes up:
  - `PATCH` (`v1.0.1`): fixes only;
  - `MINOR` (`v1.1.0`): new features;
  - `MAJOR` (`v2.0.0`): a break players notice, such as a season reset or a removed feature.
- The first production version is `v1.0.0`; its candidates are `v1.0.0-rc.1`, `v1.0.0-rc.2`…
- The `v0.0.N-beta` tags are history: staging deployed them before candidates existed. No new `-beta` tag is made.
- The tags `deployed/staging` and `deployed/production` are moved by the deploy itself, to start the next Discord changelog. Never move them by hand.

The version a player sees in the bottom-left corner is read at deploy time, not baked into the image. Staging shows `v1.0.0-rc.2` and production shows `v1.0.0`, both from the same image. When a commit carries both a release tag and a candidate tag, the release tag wins.

## 1. Cut a release candidate

On GitHub: **Releases → Draft a new release**, then:

1. **Choose a tag**: type the new tag, e.g. `v1.0.0-rc.1`, and pick **Create new tag on publish**.
2. **Target**: `develop`.
3. **Generate release notes**.
4. Tick **Set as a pre-release**. Without it nothing is deployed.
5. **Publish release**.

Or from a terminal:

```sh
gh release create v1.0.0-rc.1 --target develop --prerelease --generate-notes
```

The **Deploy to staging** workflow then runs:

1. the full CI on the candidate's commit: lint, tests, and the security scans that a push to `develop` skips. A failure stops the run here;
2. the image build, pushed to `ghcr.io/theiereman/gameble`, tagged with the commit's sha;
3. `bin/kamal deploy -d staging`, which refuses an untagged commit and waits for `/up` before switching, then the Discord message on the staging channel;
4. a commit status named `staging`, set to success on the commit. It proves the candidate passed CI and runs on staging, and promotion requires it.

A release that is not a pre-release, or whose tag is not on `develop`, deploys nothing to staging.

Before the new web container answers `/up`, its entrypoint (`bin/docker-entrypoint`) runs `bin/rails db:prepare game:backfill_weekly_pioneers game:backfill_achievements game:create_first_market_settings game:grade_members_first_run`: the migrations, the pioneers of the past weeks, the achievement backfill, the market's first settings and the members' first grading. The pioneer backfill names the first of the pioneer ranking for each past week still unnamed and runs before the achievement backfill, so the achievement it earns is granted by that backfill without a toast; it is idempotent, and a failure is reported to Sentry without stopping the boot. The first grading runs only while the feed holds no reorganisation of services: it grades every member without announcing any promotion, then posts the reorganisation, so later boots only check that the entry exists. With fewer than 20 active members it grades nobody and the nightly run does it once the cohort is reached; a first grading that fails for a member stops the boot. The backfill grants every achievement a player in good standing already meets from their history, without a toast, so an achievement a release adds reaches the players who earned it before the new code takes traffic and no live grant announces it as new. It is idempotent: a boot with nothing new to grant grants nothing. A player whose grant fails is reported to Sentry and the others still get their grants; a failure of any step as a whole stops the boot, so the container never answers and the version before keeps serving. Every step counts inside Kamal's wait for `/up`: `deploy_timeout`, unset in `config/deploy.yml` and so Kamal's default of 30 seconds, and a boot that runs past it fails the deploy. The import worker runs neither, and production runs the same steps with the same image.

## 2. Accept the candidate

Walk through staging at https://test.gameble.net, on a phone and on a desktop, in French and in English:

- [ ] the bottom-left corner shows the candidate (`v1.0.0-rc.N`);
- [ ] signed out: the landing, the legal page, a shared card link and a public profile open;
- [ ] Steam sign-in returns to the app, and sign-out returns to the landing;
- [ ] a pack opens and its reveal plays; the bank count goes down;
- [ ] the collection shows the new cards; filters and the card detail work;
- [ ] a card or the collection is shared, and the link opens signed out;
- [ ] a friend invitation is sent and accepted; a trade is proposed and accepted between two accounts;
- [ ] the settings change visibility and language;
- [ ] staff: the back-office opens, and the report queue and a player search work;
- [ ] what this release changed, read from the release notes, works as its tickets say;
- [ ] the players' note of this release is written in the **production** back-office (**Release notes → Write the note**, drafted from its commits) and marked ready, or marked as needing none: it shows on the hub once production runs the release, never on a candidate, and until then administrators see a reminder;
- [ ] for a release that adds achievements: `bin/kamal app logs -d staging -g game:backfill_achievements` shows `game:backfill_achievements: done`, a player whose history meets a new one holds it with no toast, a second boot (`bin/kamal app boot -d staging`) grants nothing more, and the time the boot took before `/up` answered is noted;
- [ ] for the first release that computes the duel profiles: `bin/kamal app logs -d staging -g game:compute_first_duel_stats` shows the number of profiles computed, a card's detail shows its DUEL block, a second boot (`bin/kamal app boot -d staging`) prints that the profiles already exist, and the time the boot took before `/up` answered is noted;
- [ ] Sentry shows no new `staging` issue for this candidate;
- [ ] the browser console shows no CSP violation.

A failure is fixed on `develop`, through its own pull request or commit like any change. Then cut the next candidate, `v1.0.0-rc.2`, and start again from step 1. A candidate is never fixed in place: no tag is moved and no candidate is promoted with a known failure.

## 3. Promote the candidate

On GitHub, from any browser, a phone's too: **Actions → Deploy to production → Run workflow**, pick the candidate's tag `v1.0.0-rc.2` in **Use workflow from** (the **Tags** tab), leave **rollback to** empty, **Run workflow**. The run checks the candidate itself (step 4) and stops before deploying anything if it may not be promoted.

Or from an up-to-date checkout, which checks the same before starting the run, and asks first:

```sh
bin/promote v1.0.0-rc.2
```

It refuses, and starts nothing, when:

- the tag is not a candidate (`vX.Y.Z-rc.N`) or is not on `develop`;
- the candidate's commit has no successful `staging` status;
- the release `vX.Y.Z` already exists;
- `main` is not an ancestor of the candidate. Nothing but production runs moves `main`, so this means someone committed to it.

Otherwise it starts the **Deploy to production** workflow from the candidate's tag, as **Run workflow** does: the run follows the workflow that candidate ran on staging. Neither way pushes or publishes anything up front: `main` and the release only change once production runs the candidate (step 4). From a terminal without `bin/promote`, the same is `gh workflow run deploy-production.yml --ref v1.0.0-rc.2`.

Never open a pull request from `develop` to `main` and never merge into `main`. A merge creates a commit staging never ran, so production would build and run an image nobody tested.

## 4. Approve the production deploy

The **Deploy to production** run started from the candidate's tag:

1. Before asking you anything, it checks, and stops at the first failure, the same as `bin/promote`:
   - the tag is a candidate (`vX.Y.Z-rc.N`), on `develop`, and the run starts from it;
   - the release `vX.Y.Z` does not exist yet;
   - `main` is an ancestor of the candidate;
   - the commit has the successful `staging` status.
2. It runs the browser tests on the candidate's commit. A failure stops the run here.
3. It copies the image staging ran, `ghcr.io/theiereman/gameble:<sha>`, to the release package `ghcr.io/theiereman/gameble-releases:<sha>`, registry-side: nothing is built. The staging package keeps only its last five images; the release package is never cleaned, so every release's image stays.
4. It waits for you. On GitHub: **Actions → Deploy to production →** the waiting run → **Review deployments → production → Approve and deploy**. Approving says the checklist of step 2 is done.
5. It tags `vX.Y.Z` on the commit in its own checkout only, so the bottom-left corner, the pre-deploy hook and the announcement read the release. `bin/kamal deploy -d production --skip-push` pulls the release image and switches once `/up` answers. Its pre-deploy hook checks again that the commit carries `vX.Y.Z` and that `origin/main` fast-forwards to it.
6. The Discord message on the production channel lists the changes since the version production ran before.
7. Once the deploy succeeded, the `publish` job fast-forwards `main` to the candidate's commit and publishes the release `vX.Y.Z` on it, marked Latest, with notes generated since the previous release, so they cover every candidate in between.

Then check:

- [ ] https://gameble.net shows `v1.0.0` in the bottom-left corner;
- [ ] Steam sign-in works;
- [ ] Sentry shows no new `production` issue in the first hour.

To refuse a deploy, use **Reject** in the same review. Nothing has changed on the server, `main` and the releases are untouched, and the release image stays in its package. To deploy that candidate later, re-run the rejected run from the same run, or promote it again. A candidate dropped for good is followed by the next one (`v1.0.0-rc.3`), under the same version.

## The switch to the lanes duel (release 1.4.11)

Release 1.4.11 changes the duel's rules, and one task ends what the shooting duel left. It is run by hand and is not part of the boot: it rebuilds every player's game decks, which would not fit in the 30 s wait for `/up`, and a later boot must not rewrite them.

Before the release, count what it will end, on a restored copy of production data (production does not run the code yet). The task writes nothing:

```sh
bin/rails game:count_switch_leftovers
```

On staging after the candidate is deployed, and on production right after the deploy, run the switch twice in a row:

```sh
bin/kamal app exec -d staging --reuse "bin/rails game:switch_to_rules_version_3"
bin/kamal app exec -d production --reuse "bin/rails game:switch_to_rules_version_3"
```

- [ ] the first run prints the counts, which match those made before the release give or take what players did since, then what it did, and ends with `done`;
- [ ] the second run ends with `nothing left to do`;
- [ ] a run that exits with an error names what it could not handle: fix it and run it again.

Until the switch has run, the new code refuses to act on a shooting duel. Do not run it again days later: it rebuilds the unedited game decks from the collection of that day.

## When something goes wrong

**CI fails on a candidate.** Staging is not deployed and the candidate gets no `staging` status, so it cannot be promoted. Fix it on `develop` and cut the next candidate.

**The production run cannot copy the staging image.** The staging package keeps its last five images, so a candidate followed by five newer ones has lost its image. Cut a new candidate of the same version and promote that one.

**The staging deploy fails.** Read the run's log. `bin/kamal app logs -d staging` shows the containers. Fix it on `develop` and cut the next candidate.

**The browser tests fail in the production run.** Nothing is deployed, `main` and the releases are untouched. Fix it on `develop`, cut the next candidate of the same version and promote it.

**The production deploy fails before switching.** Kamal keeps the old version serving: players see nothing, and `main` and the releases are untouched. Read the run's log, fix the cause and re-run the failed job from the same run. If the cause is in the code, it is a new candidate of the same version.

**The deploy succeeded but `publish` failed.** Production runs the candidate, but `main` and the release lag behind. Re-run the failed `publish` job alone: it pushes `main` and publishes the release, skipping what is already done. A `main` push refused by its ruleset means the deploy key or its bypass is missing (Setup, once).

**A release in production is broken.** Roll back first, then fix.

1. Roll back: **Actions → Deploy to production → Run workflow**, with **Use workflow from** `main`, and give **rollback to** the previous release, e.g. `v1.0.0`. The run checks the tag exists, waits for the same approval, then `bin/kamal rollback -d production <sha>` starts that version's container again and Discord announces the rollback.
2. Fix it on `develop`.
3. Cut `v1.0.1-rc.1` and follow the four steps.

A rollback reaches the versions whose containers Kamal kept on the server, the last five deployed: `bin/kamal app containers -d production` lists them, and a rollback to any other fails. An older release is brought back as a new candidate (a revert on `develop`), since `main` only moves forward.

A rollback does not undo migrations. The schema only changes in expand/contract steps, so the version before can always run on the schema after.

**A fix is urgent but `develop` holds work that cannot ship yet.** This does not happen while `develop` only takes finished work. If it ever does, cut a branch `release/1.0.x` from the release, fix it there, tag `v1.0.1-rc.1` on it, and bring the fix back to `develop`. This flow is not set up yet: decide it the first time it is needed.

## Setup, once

Before the first production deploy:

1. **GitHub environment `production`** (Settings → Environments → New environment):
   - **Required reviewers**: `theiereman`;
   - **Deployment branches and tags**: selected branches and tags: the tag pattern `v*.*.*`, for the runs started from a candidate's tag, and the branch `main`, for a rollback run, which starts from a branch;
   - **Environment secrets**:

     | Secret | Value |
     |---|---|
     | `SSH_KEY` | the private key of a key pair made for the deploy (below) |
     | `SSH_KNOWN_HOSTS` | `ssh.gameble.net ` followed by the LXC's `/etc/ssh/ssh_host_ed25519_key.pub` (`ssh-keyscan` cannot pass through the tunnel) |
     | `CLOUDFLARE_ACCESS_CLIENT_ID` | the Client ID of the Access service token `github-actions deploy production` (below) |
     | `CLOUDFLARE_ACCESS_CLIENT_SECRET` | its Client Secret |
     | `RAILS_MASTER_KEY` | the same as staging's |
     | `SECRET_KEY_BASE` | `bin/rails secret`; production's own |
     | `DATABASE_PASSWORD` | `openssl rand -hex 32`; production's own, the database superuser's |
     | `DATABASE_APP_PASSWORD` | `openssl rand -hex 32`; production's own, the app's role's (docs/operations.md, Database role) |
     | `SENTRY_DSN` | the same as staging's |
     | `STEAM_API_KEY` | the same as staging's |
     | `CLERK_SECRET_KEY` | the secret key of the Clerk **production** instance (Clerk dashboard → API keys); never the development one |
     | `ANTHROPIC_API_KEY` | a repository secret shared with staging: the Claude API key of the release-note and roadmap editors (docs/operations.md, Claude API); optional |
     | `DISCORD_WEBHOOK_PRODUCTION` | the webhook of the production announcement channel |

   `CLERK_SECRET_KEY` is the production instance's, unlike staging's, which is the development instance's (docs/operations.md, Clerk); the production publishable key is in `config/deploy.production.yml`, and the Clerk dashboard's allowed URLs for https://gameble.net must be checked once.

   Keep `SECRET_KEY_BASE`, `DATABASE_PASSWORD` and `DATABASE_APP_PASSWORD` in your password manager too: GitHub never shows a secret again. If you lose the database passwords, the app is locked out of its data; if you change the secret, every player is signed out.

2. **SSH through the tunnel.** Kamal reaches the LXC at `ssh.gameble.net`, the tunnel's SSH route, through `cloudflared access ssh` (`config/deploy.production.yml`); no port of the home lab is open. In Cloudflare Zero Trust:
   - **Networks → Tunnels →** the production tunnel **→ Public hostnames → Add**: `ssh.gameble.net`, service `SSH`, URL `localhost:22`;
   - **Access → Service auth → Service tokens → Create**: `github-actions deploy production`; its Client ID and Client Secret are the two `CLOUDFLARE_ACCESS_*` secrets above;
   - **Access → Applications → Add → Self-hosted**: domain `ssh.gameble.net`, with a policy whose action is **Service Auth** that includes that token, and a policy that **Allows** your own email, for your machine.

   On your machine, install `cloudflared`, sign in once with `cloudflared access login https://ssh.gameble.net`, and add to `~/.ssh/config`, so `ssh`, `scp` and Kamal reach the LXC as `ssh.gameble.net`:

   ```
   Host ssh.gameble.net
     User root
     ProxyCommand cloudflared access ssh --hostname %h
   ```

3. **The deploy key**, made on your machine and allowed on the production LXC:

   ```sh
   ssh-keygen -t ed25519 -N '' -C 'github-actions deploy production' -f /tmp/gameble_production_deploy
   ssh-copy-id -i /tmp/gameble_production_deploy.pub ssh.gameble.net
   gh secret set SSH_KEY --env production < /tmp/gameble_production_deploy
   rm /tmp/gameble_production_deploy /tmp/gameble_production_deploy.pub
   ```

4. **The first deploy** needs the database before the app, and the workflow's `kamal deploy` never boots an accessory. Cut, accept and promote the first candidate as usual; while its production run waits for approval, boot the database from your machine, with the production key files that `.kamal/secrets.production` reads in `config/` (`database_password.production.key` and `database_app_password.production.key` hold the same values as the environment's secrets), then give it to the app's role (docs/operations.md, Database role):

   ```sh
   bin/kamal accessory boot db -d production
   scp script/database/hand_over_to_app_role ssh.gameble.net:/usr/local/bin/hand_over_to_app_role
   ssh -t ssh.gameble.net hand_over_to_app_role
   ```

   Then approve the run: the deploy starts kamal-proxy and the app, whose `db:prepare` creates the other three databases. Every later release goes through the workflow alone.

5. **The key that pushes `main`.** The `publish` job fast-forwards `main` over SSH with a deploy key, since GitHub Actions cannot bypass a ruleset on a personal repository. The key is a deploy key with write access (**Settings → Deploy keys**, `github-actions publish main`), its private half is the repository secret `MAIN_PUSH_KEY`, and **Deploy keys** are in the bypass list of `main`'s ruleset (**Settings → Rules → Rulesets → main**), so no other deploy key may exist. The ruleset still refuses a force push or a deletion. To replace it:

   ```sh
   ssh-keygen -t ed25519 -N '' -C 'github-actions publish main' -f /tmp/gameble_main_push
   gh repo deploy-key add /tmp/gameble_main_push.pub --allow-write --title 'github-actions publish main'
   gh secret set MAIN_PUSH_KEY < /tmp/gameble_main_push
   rm /tmp/gameble_main_push /tmp/gameble_main_push.pub
   ```

6. **The Cloudflare Tunnel** must already route https://gameble.net to the LXC (`cloudflared` running there, its published application `gameble.net` → `http://localhost:80`): see `config/deploy.production.yml`.

## Never

- Never push or merge to `main` other than through a production run started from a candidate's tag.
- Never tag a release (`vX.Y.Z`) on a commit that no candidate ran on staging.
- Never move or delete a published tag. A wrong candidate is followed by the next one; a wrong release by a patch.
- Never deploy production from a machine with `--skip-hooks`. The hooks are what refuses an untested commit.
