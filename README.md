# Rallied

A group savings app where money only moves when the group votes. You can run it from Claude too.

**[Try it live](https://getrallied.vercel.app)** · runs on Base Sepolia, a test network, so no real money is involved

Friends all over the world save together. In Nigeria it's called Ajo or Esusu: everyone puts in the
same amount on a schedule. It usually depends on one person holding the cash. Rallied takes that
person out. The money sits in a shared wallet on Base and **nobody can take it on their own**. Not an
admin, not me.

(The repo is called `jfk` because that was the first name.)

## What you can do

- **Save together:** the pot builds up and only leaves by vote
- **Take turns:** each round, one person collects the whole pot, paid out on schedule
- Pay dues by hand or automatically
- Vote on spends, new members, rules and closing the group
- Get everyone's money out without Rallied, using the [emergency exit](./EMERGENCY-EXIT.md)

## Using it from Claude

Rallied has its own [MCP server](./src/modules/agents/mcp.ts) with 20 tools. You connect your own
Claude, so Rallied doesn't run a model or pay for one.

Giving an AI access to a group's money is a bad idea unless it has real limits. So the important ones
aren't in the prompt:

| What Claude can do | What limits it |
|---|---|
| Read your groups and votes | The server is built for the signed-in user on each request, so there's no user ID for the AI to change |
| Draft a spend or a rule change | A draft does nothing until you send it to a vote in Rallied |
| Pay your dues | Only after you allow it in your wallet. The contract takes the group's set amount from you and sends it to your own group's vault |
| Cast your vote | Only in groups where you've allowed it in your wallet. It's still your one vote |
| Create a group, or delete one you started | It can only delete a group that never started on Base, so there is no money in it |
| Send money anywhere else | There's no tool for it |

To pay dues and vote, you name a helper key that Rallied's server holds. You pick what it can do, the
contract enforces that and it expires within about a year.

Some things do depend on the AI behaving, like voting the way you told it to. That's in the tool
instructions, and it's why voting is off until you turn it on.

```mermaid
flowchart LR
  You -->|talk to| Claude
  Claude -->|20 MCP tools| Rallied
  Rallied -->|draft| Waiting[Waiting for you to send]
  Waiting -->|you send it| Vote[Group vote]
  Rallied -->|helper key| Contract[Contract on Base]
  Vote --> Contract
  Contract -->|only if the vote passes| Payout
```

## Start here

If you only read four files:

1. **[src/modules/agents/mcp.ts](./src/modules/agents/mcp.ts)** is the Claude connector: every tool and what it refuses to do.
2. **[contracts/src/JfkModule.sol](./contracts/src/JfkModule.sol)** holds the group's rules, votes and helper limits. It has no owner and can't be upgraded.
3. **[src/modules/groups/onchain-ai-votes.ts](./src/modules/groups/onchain-ai-votes.ts)** is how a member lets their AI vote and how they take that back.
4. **[contracts/AUDIT.md](./contracts/AUDIT.md)** is the scope and known issues, written for an outside reviewer.

## How it's tested

- 668 app tests, many against a real Postgres running in memory
- 104 contract tests, including fuzzing and 11 invariants
- Both run on every pull request, and nothing merges unless they pass

**What's missing:** the contracts haven't had an outside audit. That has to happen before real money.

## Running it

```bash
pnpm install
cp .env.example .env.local   # the defaults work for local dev
pnpm db:migrate
pnpm db:seed                 # two groups and four users
pnpm dev
```

You sign in with a Base Account wallet. `pnpm db:seed` also prints session cookies for its test users.

There's no database to install. Locally it runs PGlite, which is real Postgres inside Node. Stop
`pnpm dev` before running `db:migrate`, `db:reset` or `db:seed`, because only one process can use it
at a time.

| Command | Does |
|---|---|
| `pnpm test` | App tests |
| `cd contracts && forge test` | Contract tests (needs [Foundry](https://getfoundry.sh) and the git submodules) |
| `pnpm typecheck` / `pnpm lint` / `pnpm build` | Checks |
| `pnpm jobs tick --at 2026-09-02` | Run the scheduled jobs at a pretend date |

## Built with

Next.js 16, React 19, TypeScript, Postgres, Drizzle, Tailwind, Vitest, the MCP SDK, Solidity, Foundry,
Safe, USDC and Base.

The first version ran on Paystack, and some of that code is still here. [STATUS.md](./STATUS.md) says
where things are now and [AGENTS.md](./AGENTS.md) has the rules for working on the code.
