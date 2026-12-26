// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { Test } from "forge-std/Test.sol";
import { PoolManager, IUnlockCallback } from "../../src/01-eip1153-tstore-hook-persistence/PoolManager.sol";
import { FixedDiscountHook } from "../../src/01-eip1153-tstore-hook-persistence/FixedDiscountHook.sol";
import { PoolKey, SwapParams } from "../../src/01-eip1153-tstore-hook-persistence/Types.sol";

contract FixedHopSwapper {
    PoolManager public immutable manager;

    constructor(PoolManager manager_) {
        manager = manager_;
    }

    function swap(PoolKey calldata key, SwapParams calldata params) external {
        manager.swap(key, params);
    }
}

contract FixedRouter is IUnlockCallback {
    PoolManager public immutable manager;
    FixedHopSwapper public immutable hopSwapper;

    constructor(PoolManager manager_) {
        manager = manager_;
        hopSwapper = new FixedHopSwapper(manager_);
    }

    function execute(bytes calldata data) external returns (bytes memory) {
        return manager.unlock(data);
    }

    function unlockCallback(bytes calldata data) external returns (bytes memory) {
        (
            PoolKey memory firstKey,
            SwapParams memory firstParams,
            PoolKey memory secondKey,
            SwapParams memory secondParams
        ) = abi.decode(data, (PoolKey, SwapParams, PoolKey, SwapParams));
        hopSwapper.swap(firstKey, firstParams);
        manager.swap(secondKey, secondParams);
        return "";
    }
}

contract FixedDiscountHookTest is Test {
    PoolManager manager;
    FixedDiscountHook hook;
    FixedRouter router;

    address whitelisted = makeAddr("whitelisted");
    address other = makeAddr("other");

    function setUp() public {
        manager = new PoolManager();
        hook = new FixedDiscountHook();
        router = new FixedRouter(manager);
        hook.setWhitelist(whitelisted, true);
    }

    function _key(address c0, address c1) internal view returns (PoolKey memory) {
        return PoolKey({ currency0: c0, currency1: c1, fee: 3000, tickSpacing: 60, hooks: address(hook) });
    }

    function test_clearsTransientState_afterSwap_noBleed() public {
        hook.setWhitelist(address(router.hopSwapper()), true);
        PoolKey memory keyA = _key(makeAddr("a0"), makeAddr("a1"));
        PoolKey memory keyB = _key(makeAddr("b0"), makeAddr("b1"));
        SwapParams memory params = SwapParams({ zeroForOne: true, amountSpecified: 1_000_000, sqrtPriceLimitX96: 0 });

        vm.prank(other);
        router.execute(abi.encode(keyA, params, keyB, params));

        assertEq(manager.lastSwapFeeBps(), 3000, "second pool pays full fee when scoped transient slot was cleared");
    }

    function test_whitelistedHopSwapper_discountDoesNotBleedAcrossPools() public {
        hook.setWhitelist(address(router.hopSwapper()), true);
        PoolKey memory keyA = _key(makeAddr("c0"), makeAddr("c1"));
        PoolKey memory keyB = _key(makeAddr("d0"), makeAddr("d1"));
        SwapParams memory params = SwapParams({ zeroForOne: true, amountSpecified: 500_000, sqrtPriceLimitX96: 0 });

        vm.prank(whitelisted);
        router.execute(abi.encode(keyA, params, keyB, params));

        assertEq(manager.lastSwapFeeBps(), 3000, "non-whitelisted second hop pays full fee after per-pool clear");
    }

    function testFuzz_noStaleDiscountForUnrelatedPool(address c0, address c1, address d0, address d1, uint256 amount)
        public
    {
        vm.assume(c0 != c1 && d0 != d1 && c0 != address(0) && d0 != address(0));
        amount = bound(amount, 1, 1e24);

        PoolKey memory keyA = _key(c0, c1);
        PoolKey memory keyB = _key(d0, d1);
        SwapParams memory params =
            SwapParams({ zeroForOne: true, amountSpecified: int256(amount), sqrtPriceLimitX96: 0 });

        vm.prank(other);
        router.execute(abi.encode(keyA, params, keyB, params));

        assertEq(manager.lastSwapFeeBps(), 3000);
    }
}
