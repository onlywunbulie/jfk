/**
 * A rotating group's round on Base, from contract version 5 (part payments),
 * mirrored from `contracts/src/RotationLib.sol` (`due`, `roundPaid`,
 * `refundRound`) so the screens ask for and show exactly what the contract
 * takes and gives back. Pure: amounts are USDC base units in a `bigint`.
 *
 * The rule: a round counts as paid only once all of it is in. A payment
 * first clears any debt; what's left is part of this round, and the next
 * payment takes only the rest. `rotation-round.test.ts` runs the same cases
 * as the Foundry suite.
 */

/** The first contract version with part payments. Older versions take the whole contribution every time. */
export const PART_PAYMENTS_FROM_VERSION = 5;

/**
 * What a payment takes now (`contribute`, or a helper's `collect`): the
 * contribution, or only the rest of this round once part of it is paid, and
 * never more than what's owed plus the rest of the round. Null when the
 * contract would refuse it: this round is paid and nothing is owed.
 */
export function rotationDue(contribution: bigint, debt: bigint, roundPaid: bigint): bigint | null {
  const rest = contribution - roundPaid;
  if (debt === 0n && rest === 0n) return null;
  return debt + rest < contribution ? debt + rest : contribution;
}

/**
 * Closing mid-round: each member, in order, gets back exactly what they put
 * toward this round (`roundPaidBy`), never more than is left in the pot.
 */
export function roundRefunds(pot: bigint, roundPaid: readonly bigint[]): bigint[] {
  let left = pot;
  return roundPaid.map((paid) => {
    const back = paid < left ? paid : left;
    left -= back;
    return back;
  });
}
