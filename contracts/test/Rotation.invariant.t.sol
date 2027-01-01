// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.28;

import {Test, console2} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Safe} from "@safe/Safe.sol";
import {JfkModule} from "../src/JfkModule.sol";
import {JfkSetup} from "../src/JfkSetup.sol";
import {JfkBase, MockUSDC} from "./JfkBase.sol";

/**
 * Drives one rotating group through random sequences of what really happens:
 * people pay or don't, time passes, payouts go out, friends cover debts,
 * people leave, automatic dues go on and off (version 4: no automatic dues,
 * no collecting), friends cover part of a debt, and the group votes a new
 * amount (version 5: part payments). It counts every dollar in and out.
 */
contract RotationHandler is Test {
    JfkModule internal module;
    MockUSDC internal usdc;
    address internal safe;
    address[] public people;

    uint256 internal constant CONTRIBUTION = 50e6;

    uint256 public payouts;
    uint256 public covers;
    uint256 public partCovers;
    uint256 public newAmounts;
    address public friend = makeAddr("friend");

    constructor(JfkModule module_, MockUSDC usdc_, address safe_, address[] memory people_) {
        module = module_;
        usdc = usdc_;
        safe = safe_;
        people = people_;
    }

    /// Pays at the group's current amount (it changes by vote between cycles).
    function pay(uint256 who) external {
        address member = people[who % people.length];
        (, uint256 contribution,,,,,) = module.getGroup(safe);
        usdc.mint(member, contribution);
        vm.startPrank(member);
        usdc.approve(address(module), contribution);
        try module.contribute(safe) {} catch {}
        usdc.approve(address(module), 0);
        vm.stopPrank();
    }

    function wait(uint256 hoursAhead) external {
        vm.warp(block.timestamp + bound(hoursAhead, 1, 40 days / 1 hours) * 1 hours);
    }

    function payTurn() external {
        try module.payTurn(safe) {
            payouts++;
        } catch {}
    }

    function cover(uint256 who) external {
        address debtor = people[who % people.length];
        uint256 owed = module.debtOf(safe, debtor);
        if (owed == 0) return;
        usdc.mint(friend, owed);
        vm.startPrank(friend);
        usdc.approve(address(module), owed);
        module.coverDebt(safe, debtor, owed);
        vm.stopPrank();
        covers++;
    }

    /// A friend covers any part of a debt, so debts stop being whole contributions.
    function coverPart(uint256 who, uint256 part) external {
        address debtor = people[who % people.length];
        uint256 owed = module.debtOf(safe, debtor);
        if (owed == 0) return;
        uint256 amount = bound(part, 1, owed);
        usdc.mint(friend, amount);
        vm.startPrank(friend);
        usdc.approve(address(module), amount);
        module.coverDebt(safe, debtor, amount);
        vm.stopPrank();
        if (amount < owed) partCovers++;
        else covers++;
    }

    /// Everyone votes a new amount; it takes effect when the next cycle starts.
    function changeContribution(uint256 amount) external {
        amount = bound(amount, 1e6, 100e6);
        address[] memory owners = Safe(payable(safe)).getOwners();
        vm.prank(owners[0]);
        try module.propose(safe, JfkModule.Action.CHANGE_CONTRIBUTION, abi.encode(amount)) returns (uint256 id) {
            for (uint256 i = 0; i < owners.length; i++) {
                vm.prank(owners[i]);
                try module.vote(safe, id, JfkModule.Choice.YES) {} catch {}
            }
            try module.execute(safe, id) {
                newAmounts++;
            } catch {}
        } catch {}
    }

    /// Turns a member's automatic dues on (a helper that may collect) or off.
    function autoDues(uint256 who, bool on) external {
        address member = people[who % people.length];
        vm.prank(member);
        if (on) {
            try module.setHelper(safe, makeAddr("rallied"), 4, uint64(block.timestamp + 300 days)) {} catch {}
        } else {
            try module.revokeHelper(safe) {} catch {}
        }
    }

    function leave(uint256 who) external {
        address member = people[who % people.length];
        vm.prank(member);
        try module.leave(safe) {} catch {}
    }
}

contract RotationInvariantTest is JfkBase {
    RotationHandler internal handler;
    address internal safe;
    address[] internal people;

    function setUp() public override {
        super.setUp();
        people = members(4);
        bytes memory setupData = abi.encodeCall(
            JfkSetup.setupForRotatingGroup,
            (
                module,
                IERC20(address(usdc)),
                CONTRIBUTION,
                defaultThresholds(),
                QUORUM,
                VOTING_PERIOD,
                PAY_GAP,
                uint32(28 days),
                uint32(3 days),
                uint64(block.timestamp + 28 days)
            )
        );
        bytes memory initializer = abi.encodeCall(
            Safe.setup,
            (people, people.length, address(setupHelper), setupData, address(0), address(0), 0, payable(address(0)))
        );
        safe = address(factory.createProxyWithNonce(address(singleton), initializer, 1));

        handler = new RotationHandler(module, usdc, safe, people);
        targetContract(address(handler));
    }

    /// Shows each run reached real payouts and debts, so passing means something.
    function afterInvariant() external view {
        console2.log("payouts", handler.payouts(), "debts covered", handler.covers());
        console2.log("part covers", handler.partCovers(), "new amounts voted", handler.newAmounts());
    }

    /// Money owed is always owed to someone: every debt matches a shortfall, as getShortfalls lists them.
    function invariant_debtsEqualWhatIsOwed() public view {
        uint256 debts;
        for (uint256 i = 0; i < people.length; i++) {
            debts += module.debtOf(safe, people[i]);
        }
        assertEq(debts, totalShortOf(safe));
    }

    /// Skipping people to the back never loses or duplicates a seat.
    function invariant_everyoneHasAtMostOneSeat() public view {
        (address[] memory order, address[] memory joining) = module.getOrder(safe);
        for (uint256 i = 0; i < order.length; i++) {
            for (uint256 j = i + 1; j < order.length; j++) {
                assertTrue(order[i] != order[j]);
            }
            for (uint256 j = 0; j < joining.length; j++) {
                assertTrue(order[i] != joining[j]);
            }
        }
    }

    /// Between payouts, the vault holds exactly this round's payments: nothing more, nothing less.
    function invariant_theVaultHoldsOnlyThisRound() public view {
        (,,,,,,, uint256 roundPot,) = module.getRotation(safe);
        assertEq(usdc.balanceOf(safe), roundPot);
    }

    /**
     * Version 5: a round counts as paid only once all of it is in. Whoever is
     * marked paid put in exactly the contribution; anyone else, less; and
     * this round's pot is exactly what was put toward it, so a closing
     * refund or a payout can never take one member's money for another.
     */
    function invariant_aRoundIsPaidOnlyWhenAllOfItIsIn() public view {
        (, uint256 contribution,,,,,) = module.getGroup(safe);
        (,,,,,,, uint256 roundPot,) = module.getRotation(safe);
        (address[] memory order,) = module.getOrder(safe);
        uint256 paidInFull;
        uint256 credited;
        for (uint256 i = 0; i < order.length; i++) {
            (, bool paid,,) = module.rotationStatus(safe, order[i]);
            uint256 part = module.roundPaidBy(safe, order[i]);
            if (paid) {
                paidInFull++;
                assertEq(part, contribution, "marked paid with less than the contribution");
            } else {
                assertLt(part, contribution, "a full payment not marked paid");
            }
            credited += part;
        }
        assertGe(roundPot, contribution * paidInFull, "the pot is short of what the paid rounds promise");
        assertEq(credited, roundPot, "the pot is exactly what was put toward this round");
    }

    /**
     * Every dollar is accounted for: it's with a member, the friend who
     * covers debts, or the vault. Never the module, never anyone else.
     */
    function invariant_moneyNeverGoesAnywhereElse() public view {
        uint256 held = usdc.balanceOf(safe) + usdc.balanceOf(handler.friend());
        for (uint256 i = 0; i < people.length; i++) {
            held += usdc.balanceOf(people[i]);
        }
        assertEq(held, usdc.totalSupply());
        assertEq(usdc.balanceOf(address(module)), 0);
    }
}
