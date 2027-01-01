import { describe, expect, it } from "vitest";
import { roundRefunds, rotationDue } from "@/lib/chain/rotation-round";

// The same cases as contracts/test/Rotation.t.sol's part-payment tests
// (version 5), so the app asks for exactly what the contract takes.
const C = 50_000_000n; // a $50 contribution

describe("what a payment takes in a rotating group (version 5)", () => {
  it("takes the contribution when nothing is owed and nothing is paid yet", () => {
    expect(rotationDue(C, 0n, 0n)).toBe(C);
  });

  it("takes the contribution while a debt is owed: the debt is paid first, out of it", () => {
    expect(rotationDue(C, C, 0n)).toBe(C);
    expect(rotationDue(C, C / 2n, 0n)).toBe(C); // (a) half covered by a friend: half to the debt, half to this round
    expect(rotationDue(2n * C, C, 0n)).toBe(2n * C); // (b) owed at the old amount after it went up
  });

  it("after a part payment, takes only the rest of the round", () => {
    expect(rotationDue(C, 0n, C / 2n)).toBe(C / 2n);
    expect(rotationDue(2n * C, 0n, C)).toBe(C);
  });

  it("never takes more than the contribution, or more than what's owed plus the rest of the round", () => {
    for (const [contribution, debt, paid] of [
      [C, 0n, 1n],
      [C, 3n, 0n],
      [C, 7n * C, 0n],
      [3n, 2n, 0n],
    ] as const) {
      const due = rotationDue(contribution, debt, paid)!;
      expect(due).toBeLessThanOrEqual(contribution);
      expect(due).toBeLessThanOrEqual(debt + contribution - paid);
      expect(due).toBeGreaterThan(0n);
    }
  });

  it("is refused once the round is paid and nothing is owed", () => {
    expect(rotationDue(C, 0n, C)).toBeNull();
  });
});

describe("closing mid-round (version 5)", () => {
  it("(c) gives a part payment back only what was paid, and a full one in full", () => {
    // people[0] paid half this round, people[3] paid in full; the pot holds both.
    expect(roundRefunds(C + C / 2n, [C / 2n, 0n, 0n, C])).toEqual([C / 2n, 0n, 0n, C]);
  });

  it("never gives back more than is in the pot", () => {
    expect(roundRefunds(C, [C, C])).toEqual([C, 0n]);
    expect(roundRefunds(0n, [C])).toEqual([0n]);
  });
});
