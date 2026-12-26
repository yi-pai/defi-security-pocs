// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { IERC20 } from "forge-std/interfaces/IERC20.sol";

/// @title SimpleAmm
/// @notice Constant-product AMM with synchronous reserve updates for oracle demos.
contract SimpleAmm {
    IERC20 public immutable token0;
    IERC20 public immutable token1;

    uint256 public reserve0;
    uint256 public reserve1;

    event Swap(address indexed trader, bool zeroForOne, uint256 amountIn, uint256 amountOut);

    constructor(IERC20 token0_, IERC20 token1_, uint256 initial0, uint256 initial1) {
        token0 = token0_;
        token1 = token1_;
        reserve0 = initial0;
        reserve1 = initial1;
    }

    function spotPrice1e18() public view returns (uint256) {
        require(reserve0 > 0, "empty");
        return (reserve1 * 1e18) / reserve0;
    }

    /// @dev x * y = k swap with 0.30% fee on input.
    function swap(bool zeroForOne, uint256 amountIn) external returns (uint256 amountOut) {
        require(amountIn > 0, "in");
        if (zeroForOne) {
            uint256 amountInWithFee = amountIn * 997;
            amountOut = (amountInWithFee * reserve1) / (reserve0 * 1000 + amountInWithFee);
            reserve0 += amountIn;
            reserve1 -= amountOut;
            token0.transferFrom(msg.sender, address(this), amountIn);
            token1.transfer(msg.sender, amountOut);
        } else {
            uint256 amountInWithFee = amountIn * 997;
            amountOut = (amountInWithFee * reserve0) / (reserve1 * 1000 + amountInWithFee);
            reserve1 += amountIn;
            reserve0 -= amountOut;
            token1.transferFrom(msg.sender, address(this), amountIn);
            token0.transfer(msg.sender, amountOut);
        }
        emit Swap(msg.sender, zeroForOne, amountIn, amountOut);
    }
}
