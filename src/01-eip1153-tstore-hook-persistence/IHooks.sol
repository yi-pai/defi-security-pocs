// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { PoolKey, SwapParams } from "./Types.sol";

/// @title IHooks
/// @notice Minimal hook surface used by `PoolManager` during `swap`.
interface IHooks {
    function beforeSwap(address sender, PoolKey calldata key, SwapParams calldata params)
        external
        returns (bytes4 selector, uint256 beforeSwapDelta, uint256 feeOverride);

    function afterSwap(address sender, PoolKey calldata key, SwapParams calldata params, int256 delta)
        external
        returns (bytes4 selector, int128 afterSwapDelta);
}
