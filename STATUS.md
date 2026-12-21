# Where Rallied is (handoff)

Read this first in a new session, then continue from **Next up**. Keep it current:
update it when a feature lands or a decision is made. Product rules the user set
are also in Claude's memory (`product-rules-nov`).

_Last updated: 2026-12-21._

## Live

- **Site:** https://getrallied.vercel.app (Vercel + Neon), deploys on every merge
  to `master` (protected: PR + passing CI + the founder's merge; see below).
- **Network:** Base Sepolia (test money only).
- **Contracts:** v4 `JfkModule` 0xd3E740d6ec186be9e4073367dd9f54caae175Db0 and
  `JfkSetup` 0x6D418561efABD8270500aD7EA1a2f0079fCA61bE (record:
  `contracts/deployments/base-sepolia.json`). New groups start on v4; groups
  started earlier stay on v3 or v2, and `src/lib/chain/module.ts` reads
  which contract each vault uses.

## Working

- Wallet sign-in; groups created in Rallied (Rall's chat) or by Claude; start on Base.
- Dues by hand and automatic (daily job, 07:00 UTC); votes on spends, members,
  rules, amount, closing, the payout order; passed votes carried out on Base.
- **Rotating savings (Ajo), contract v3:** turns paid automatically on the due
  date; missed rounds become public debts repaid to whoever was short; miss
  before your turn and you collect last; dues locked on after your turn;
  cycles roll on; anyone can cover a debt. Automatic dues are required (in the
  app; v3 can't enforce it).
- **Claude (MCP, `src/modules/agents/mcp.ts`):** read groups and votes, create
  groups, draft every proposal type, invite links, start on Base, automatic
  dues, pay dues, delete a group, change the payout order, cover a debt, set a
  group picture/banner from a link or upload an attached file, and **vote** for
  the user where they allowed it (`/ai-votes/<group>`).
- Group pictures and banners (Vercel Blob), Discord-style group profile panel.
- Polish: no pills, loading/error screens, $ everywhere, quiet scrollbars,
  Iconoir icons, names for wallet users, connect-Claude reminder.
- **Notifications (no email, by the user's choice)** in `src/modules/notifications`:
  Rallied reads Base for what needs each member (new vote, last day to vote,
  result, your turn paid, a round owed, dues by hand due, automatic dues
  failing; plus someone covering your debt, checked against the covering
  transaction, and someone joining a group not yet on Base), stores each once
  (`notifications`, unique key per user), and alerts their devices by Web
  Push. Checked right after a proposal is sent or a vote cast (in Rallied or
  by Claude) and in the 07:00 job. The bell on the rail lists them; the
  profile has an Alerts switch; a bar offers alerts once (iPhone: Add to Home
  Screen first). Claude's `whats_new` tool reads the same check.
- Rotating groups show this round and the next payout (sidebar, #general,
  #about dues, #transactions, Claude's list_groups), not a balance.
- A vote to add someone who owes in another rotating group warns how much
  (never which group), on the vote card and in Claude's list_proposals.
- **Emergency exit** (`/groups/<id>/exit`, linked from #rules): every member
  approves one payout on Base from their own wallet (`approveHash`; they pay
  the tiny fee), then anyone pays everyone out, without Rallied's contract or
  database. `pnpm exit:plan <vault>` and `EMERGENCY-EXIT.md` do it with no
  Rallied at all. Tested with smart-wallet owners (`EmergencyExit.t.sol`).
- A separate helper key (`HELPER_PRIVATE_KEY`, `src/lib/chain/helper-key.ts`)
  collects automatic dues and casts AI votes; the fee wallet only pays fees,
  starts groups, carries out votes and pays turns. Setups on the old key keep
  working and show "Renew once". Unset, the fee wallet does both jobs.

## Waiting to be seen working live

- The first rotating payout: test group **Ajo Test** (vault
  0xb151f44e361780b7357ac9ce2d46f0f1472f8467) pays out 2026-11-25 07:00 UTC.
  Check #transactions ("Your turn, round 1") and #payout order ("Last payout").
- Alerts on a real phone: needs `NEXT_PUBLIC_VAPID_PUBLIC_KEY` and
  `VAPID_PRIVATE_KEY` in Vercel (`npx web-push generate-vapid-keys`), then a
  redeploy. Then a morning Claude task that calls whats_new.
- Voting through Claude; covering a debt; uploading an attached photo through
  Claude (needs code execution with network access in Claude's settings).

## Next up

1. Before real money: the v4 audit (outside help), Neon backups, then mainnet.
   v4 is done (`contracts/NEXT-VERSION.md`). The v4 address must be in
   Coinbase's paymaster allowlist (the user's CDP dashboard).
2. The user's own to-do: a free uptime monitor on `/api/health`.

## How to work here

- `AGENTS.md` has the commands and rules.
- **Branch, PR, CI, founder merges.** `master` is protected and **every merge to
  `master` deploys to production** (Vercel). Never push to `master`. Work on a
  branch, push it, open a PR into `master`, and wait for CI to pass. The founder
  merges; nobody else does. Commit freely on your branch; open the PR when the
  work is ready for review.
- Full `pnpm test` takes about 10 minutes locally on Windows (about 2 in CI): run it in the background, or run
  the affected folders (`npx vitest run src/modules/groups ...`).
- Contracts: `cd contracts && ~/.foundry/bin/forge test`.

## CI

`.github/workflows/ci.yml` runs on every PR to `master` and on every push to
`master`. Job `app`: `pnpm typecheck`, `pnpm lint` (no warnings allowed) and
`pnpm test` (in-memory PGlite, no database or secrets needed, ~30 min cap). Job
`contracts`: `forge test` in `contracts/`. It only checks; it never deploys. A
new push to a PR cancels that PR's older run. Fix a red run before asking for a
merge. To make CI a hard gate, `master`'s branch protection should list both jobs
(`App (typecheck, lint, test)`, `Contracts (forge test)`) as required checks.
