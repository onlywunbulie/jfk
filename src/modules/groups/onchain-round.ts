import "server-only";
import type { Address } from "viem";
import { jfkRotationAbi } from "@/lib/chain/abis";
import { publicClient } from "@/lib/chain/client";
import type { GroupModule } from "@/lib/chain/module";
import { PART_PAYMENTS_FROM_VERSION, rotationDue } from "@/lib/chain/rotation-round";

/**
 * What paying dues takes from `wallet` right now, as the contract will
 * compute it: the contribution, except in a rotating group on version 5 or
 * later, where a part-paid round takes only the rest (see `rotationDue`).
 * Null when the contract would refuse: this round is paid and nothing is owed.
 */
export async function duesOnBase(module: GroupModule, safe: Address, wallet: Address, contribution: bigint): Promise<bigint | null> {
  if (module.version < PART_PAYMENTS_FROM_VERSION) return contribution;
  const client = publicClient();
  const jfk = { address: module.address, abi: jfkRotationAbi } as const;
  const [on] = await client.readContract({ ...jfk, functionName: "getRotation", args: [safe] });
  if (!on) return contribution;
  const [debt, roundPaid] = await Promise.all([
    client.readContract({ ...jfk, functionName: "debtOf", args: [safe, wallet] }),
    client.readContract({ ...jfk, functionName: "roundPaidBy", args: [safe, wallet] }),
  ]);
  return rotationDue(contribution, debt, roundPaid);
}
