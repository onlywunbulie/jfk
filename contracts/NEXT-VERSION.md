# What the next contract version (v5) changes

Each group's move to a new version is by its own vote (MIGRATE_MODULE), as
for every version. **v5 is not deployed.** The source says `VERSION = "5"`;
whether and when it goes to Base Sepolia or mainnet is the founder's call.
Groups already on v3 or v4 keep the bug below until they vote to move.

## In v5 so far (not deployed)

1. **A round counts as paid only once all of it is in** (rotating groups; an
   audit finding). Before, when a member owed a debt, a payment cleared the
   debt first and whatever was left marked the whole round paid, even when
   it was less than the contribution: after a friend covered part of a debt
   (`coverDebt` takes any amount), or after the amount went up by vote while
   someone owed at the old amount. That round's holder was paid short with no
   debt on record, and closing refunded that payer a full contribution, out
   of someone else's payment. Now:
   - What's left after a debt is recorded as part of this round
     (`roundPaidBy`, a new view), and the member isn't marked paid.
   - Paying again (by hand, or a helper's `collect`) takes only the rest of
     the round, never more than the contribution or more than they owe plus
     the rest of the round (`RotationLib.due`). So nobody can overpay and no
     money arrives without somewhere to go.
   - At payout, the part paid goes to the holder with everything else; only
     the missing part becomes a debt, owed to the holder.
   - Closing refunds each member exactly what they put toward the round.
   - New invariant: the round's pot is exactly what was put toward it, and
     everyone marked paid put in exactly the contribution.

   The app (`src/lib/chain/rotation-round.ts`) mirrors `due` and the closing
   refunds for vaults on version 5 or later, so it asks for and approves
   exactly what the contract takes.

## Done in v4 (2026-11-26, Base Sepolia)

1. **No "every vote needs a human".** A member can always vote either directly
   or through their helper (their AI). The rules payload keeps its old shape;
   the last field is ignored.
2. **No automatic dues, no collecting your turn** (rotating groups). When a
   turn is paid, anyone in line without a live helper holding the collect
   power goes to the back, keeping their order, and the pot goes to the next
   member who has one. If nobody in line has one, the turn is paid as before.
3. **Everything a successor module needs is readable**: `getShortfalls` lists
   who each unpaid shortfall is owed to. (`totalShort` and `totalPaidIn` are
   gone from the outside: add up `getShortfalls` and `paidIn` instead.)

Groups started on v3 or v2 stay there; v4 is for groups started from
2026-11-26, and for mainnet. A v5 that takes groups over would read their
state through v4's views.
