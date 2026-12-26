// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { BaseDiscountHook } from "./BaseDiscountHook.sol";
import { PoolId, PoolIdLibrary, PoolKey } from "./Types.sol";
import { TransientStorage } from "./TransientStorage.sol";

/// @title FixedDiscountHook
/// @notice Scopes transient discount flags per `PoolId`, overwrites on entry, and zeroes in `afterSwap`.
contract FixedDiscountHook is BaseDiscountHook {
    using PoolIdLibrary for PoolKey;

    function _discountSlot(PoolKey calldata key) internal pure returns (bytes32) {
        return keccak256(abi.encode(key.toId(), bytes32("hook.discount")));
    }

    function _setDiscountFlag(PoolKey calldata key) internal override {
        TransientStorage.tstore(_discountSlot(key), 1);
    }

    function _loadDiscountFlag(PoolKey calldata key) internal view override returns (uint256) {
        return TransientStorage.tload(_discountSlot(key));
    }

    function _clearDiscountFlag(PoolKey calldata key) internal override {
        TransientStorage.tstore(_discountSlot(key), 0);
    }
}
