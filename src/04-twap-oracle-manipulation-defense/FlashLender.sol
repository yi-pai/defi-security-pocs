// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { IERC20 } from "forge-std/interfaces/IERC20.sol";

/// @title FlashLender
/// @notice Single-asset flash lender with a flat 0.09% fee.
interface IFlashBorrower {
    function onFlashLoan(address token, uint256 amount, uint256 fee, bytes calldata data) external;
}

contract FlashLender {
    IERC20 public immutable token;
    uint256 public constant FEE_BPS = 9;

    constructor(IERC20 token_) {
        token = token_;
    }

    function flashLoan(uint256 amount, bytes calldata data) external {
        uint256 fee = (amount * FEE_BPS) / 10_000;
        uint256 balanceBefore = token.balanceOf(address(this));
        require(balanceBefore >= amount, "liquidity");

        token.transfer(msg.sender, amount);
        IFlashBorrower(msg.sender).onFlashLoan(address(token), amount, fee, data);
        require(token.balanceOf(address(this)) >= balanceBefore + fee, "repay");
    }
}
