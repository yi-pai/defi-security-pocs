// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { BaseDiscountHook } from "./BaseDiscountHook.sol";
import { IHooks } from "./IHooks.sol";
import { PoolKey, SwapParams } from "./Types.sol";
import { TransientStorage } from "./TransientStorage.sol";

/// @title VulnerableDiscountHook
/// @notice Stores the discount flag in a single unscoped transient slot and never clears it in `afterSwap`.
/// @dev A nested or multi-hop swap in the same `unlock()` can observe stale `1` and force a 0% fee override.
contract VulnerableDiscountHook is BaseDiscountHook {
    function _setDiscountFlag(PoolKey calldata) internal override {
        TransientStorage.tstore(FEE_SLOT, 1);
    }

    function _loadDiscountFlag(PoolKey calldata) internal view override returns (uint256) {
        return TransientStorage.tload(FEE_SLOT);
    }

    function _clearDiscountFlag(PoolKey calldata) internal override {
        // BUG: intentional omission — stale transient state survives until the transaction ends.
    }

    /// @inheritdoc IHooks
    function afterSwap(address, PoolKey calldata, SwapParams calldata, int256)
        external
        pure
        override
        returns (bytes4 selector, int128 afterSwapDelta)
    {
        selector = IHooks.afterSwap.selector;
        afterSwapDelta = 0;
    }
}
