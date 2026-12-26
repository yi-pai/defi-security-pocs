// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/// @title Types
/// @notice Minimal Uniswap v4-style pool identifiers and swap parameters for the hook harness.
type PoolId is bytes32;

struct PoolKey {
    address currency0;
    address currency1;
    uint24 fee;
    int24 tickSpacing;
    address hooks;
}

struct SwapParams {
    bool zeroForOne;
    int256 amountSpecified;
    uint160 sqrtPriceLimitX96;
}

// Fee override flag returned from `beforeSwap` (v4-style encoding).
uint256 constant OVERRIDE_FEE_FLAG = 0x400000;

library PoolIdLibrary {
    function toId(PoolKey memory key) internal pure returns (PoolId poolId) {
        poolId = PoolId.wrap(keccak256(abi.encode(key.currency0, key.currency1, key.fee, key.tickSpacing, key.hooks)));
    }
}
