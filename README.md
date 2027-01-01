# Rallied

Onchain treasuries with quorum-gated execution and scoped agent delegation over MCP.

**[Live deployment](https://getrallied.vercel.app)** · Base Sepolia (testnet, no real funds)

Each treasury is a Safe smart account holding USDC, governed by a custom Safe module. Funds move
only through a passed proposal, the agreed payout schedule or unanimous member signatures. The module is **ownerless and
non-upgradeable**, so there's no admin key and no privileged path to the funds, including for me.

(The repo is called `jfk` because that was the first name.)

## Capabilities

- **Pooled treasuries:** funds leave only by passed proposal
- **Rotating treasuries:** scheduled payouts in a fixed order, with missed contributions tracked as onchain debt
- Recurring USDC contributions, pushed by hand or pulled by a delegated key
- Onchain governance over spends, membership, parameters, payout order and closing
- Passkey-friendly smart wallet sign-in with sponsored gas
- Permissionless [emergency exit](./EMERGENCY-EXIT.md) that doesn't depend on Rallied's contracts or database

## Agent architecture

Rallied exposes a stateless [MCP server](./src/modules/agents/mcp.ts) over Streamable HTTP with 20 tools
behind OAuth. It's bring-your-own-model: members connect their own Claude, so there's no inference on
Rallied's side.

The design assumes the model can be wrong or manipulated. Critical constraints are enforced at the
authorization and contract layers, outside the prompt:

| Agent action | Enforcement |
|---|---|
| Read treasury and proposal state | Identity is bound server-side from the access token on every request. No tool takes a user ID |
| Draft a proposal | Human in the loop. Drafts are inert until the member submits them |
| Pay a contribution | Wallet-signed delegation plus a USDC allowance. The module fixes the amount and the destination vault and rate-limits collection |
| Cast a vote | Opt-in per treasury through a wallet-signed vote permission. One member, one vote |
| Create or delete a treasury | Deletion is limited to the creator and to treasuries never deployed onchain, so no funds are in scope |
| Arbitrary transfer | No such tool exists |

Delegation uses a **helper key** held by Rallied's server. Its permissions are a bitmask (propose, vote,
collect) that the module checks on every call, with a mandatory expiry capped at 366 days.

**Residual trust:** some behaviour is still prompt-level, such as voting the way the member asked. That's
why vote delegation is off by default.

```mermaid
flowchart LR
  Member -->|prompts| Claude
  Claude -->|MCP over OAuth| Server[Rallied MCP server]
  Server -->|inert draft| Review[Member review]
  Review -->|submits| Proposal[Onchain proposal]
  Server -->|scoped helper key| Module[Safe module]
  Proposal --> Module
  Module -->|proposal passes| Execution[USDC payout]
```

## Start here

If you only read four files:

1. **[src/modules/agents/mcp.ts](./src/modules/agents/mcp.ts)** is the MCP server: tool schemas, scope checks and refusal paths.
2. **[contracts/src/JfkModule.sol](./contracts/src/JfkModule.sol)** is the Safe module: governance, execution and helper permissions.
3. **[src/modules/groups/onchain-ai-votes.ts](./src/modules/groups/onchain-ai-votes.ts)** is vote delegation: granting, using and revoking it.
4. **[contracts/AUDIT.md](./contracts/AUDIT.md)** is the audit scope, trust assumptions and known issues.

## Verification

- 668 application tests, many against in-memory Postgres
- 104 Foundry tests: unit, fuzz and 11 stateful invariants
- Both suites are required CI checks on a protected `master`

**Not done yet:** an external contract audit, which gates mainnet.

## Running it

```bash
pnpm install
cp .env.example .env.local   # the defaults work for local dev
pnpm db:migrate
pnpm db:seed                 # seed data with four users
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
