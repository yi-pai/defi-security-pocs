// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { Test } from "forge-std/Test.sol";
import { VulnerableEthPool } from "../../src/03-amm-readonly-reentrancy-guard/VulnerableEthPool.sol";
import { VulnerableLending } from "../../src/03-amm-readonly-reentrancy-guard/VulnerableLending.sol";
import { FixedEthPool } from "../../src/03-amm-readonly-reentrancy-guard/FixedEthPool.sol";
import { FixedLending } from "../../src/03-amm-readonly-reentrancy-guard/FixedLending.sol";
import { ReentrancyGuard } from "../../src/03-amm-readonly-reentrancy-guard/ReentrancyGuard.sol";

contract ReadonlyAttackContract {
    VulnerableEthPool pool;
    VulnerableLending lending;
    bool entered;

    constructor(VulnerableEthPool pool_, VulnerableLending lending_) {
        pool = pool_;
        lending = lending_;
    }

    function attack(uint256 lpAmount) external {
        pool.removeLiquidity(lpAmount);
    }

    receive() external payable {
        if (!entered) {
            entered = true;
            uint256 max = lending.maxBorrow(address(this));
            if (max > 0) {
                lending.borrow(max);
            }
        }
    }
}

contract FixedReadonlyAttackContract {
    FixedEthPool pool;
    FixedLending lending;
    bool entered;

    constructor(FixedEthPool pool_, FixedLending lending_) {
        pool = pool_;
        lending = lending_;
    }

    function attack(uint256 lpAmount) external {
        pool.removeLiquidity(lpAmount);
    }

    receive() external payable {
        if (!entered) {
            entered = true;
            lending.maxBorrow(address(this));
        }
    }
}

contract ReadonlyReentrancyTest is Test {
    function test_vulnerableLending_mispricesDuringEthCallback() public {
        VulnerableEthPool pool = new VulnerableEthPool();
        VulnerableLending lending = new VulnerableLending(pool);
        vm.deal(address(lending), 1_000 ether);

        ReadonlyAttackContract attacker = new ReadonlyAttackContract(pool, lending);
        vm.deal(address(attacker), 100 ether);
        vm.prank(address(attacker));
        pool.addLiquidity{ value: 100 ether }();

        uint256 attackerLp = pool.lpBalance(address(attacker));
        uint256 priceBefore = pool.getVirtualPrice();

        vm.prank(address(attacker));
        attacker.attack(attackerLp);

        uint256 borrowed = lending.debt(address(attacker));
        assertGt(borrowed, 0, "stale virtual price enables borrowing during removal callback");
        assertGt(borrowed, (attackerLp * priceBefore) / 1e18 / 2, "borrow uses pre-update reserve snapshot");
    }

    function test_fixedLending_revertsOnStaleVirtualPriceRead() public {
        FixedEthPool pool = new FixedEthPool();
        FixedLending lending = new FixedLending(pool);
        vm.deal(address(lending), 500 ether);

        FixedReadonlyAttackContract attacker = new FixedReadonlyAttackContract(pool, lending);
        vm.deal(address(attacker), 50 ether);
        vm.prank(address(attacker));
        pool.addLiquidity{ value: 50 ether }();

        uint256 lp = pool.lpBalance(address(attacker));

        vm.prank(address(attacker));
        vm.expectRevert(ReentrancyGuard.ReentrancyGuardReentrant.selector);
        attacker.attack(lp);
    }

    function test_fixedPool_normalWithdraw_succeeds() public {
        FixedEthPool pool = new FixedEthPool();
        address user = makeAddr("user");
        vm.deal(user, 10 ether);
        vm.prank(user);
        pool.addLiquidity{ value: 10 ether }();
        uint256 lp = pool.lpBalance(user);
        vm.prank(user);
        pool.removeLiquidity(lp);
        assertEq(pool.lpBalance(user), 0);
    }
}
