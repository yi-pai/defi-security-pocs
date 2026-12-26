// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { SimpleAmm } from "./SimpleAmm.sol";
import { IERC20 } from "forge-std/interfaces/IERC20.sol";

/// @title VulnerableSpotLending
/// @notice Lends `token1` against `token0` collateral using instantaneous AMM spot price (manipulable in one block).
contract VulnerableSpotLending {
    SimpleAmm public immutable amm;
    IERC20 public immutable token0;
    IERC20 public immutable token1;

    mapping(address => uint256) public collateral;
    mapping(address => uint256) public debt;

    uint256 public constant MAX_LTV_BPS = 7500;

    constructor(SimpleAmm amm_) {
        amm = amm_;
        token0 = amm.token0();
        token1 = amm.token1();
    }

    function depositCollateral(uint256 amount) external {
        collateral[msg.sender] += amount;
        token0.transferFrom(msg.sender, address(this), amount);
    }

    function spotPrice() public view returns (uint256) {
        return amm.spotPrice1e18();
    }

    function maxBorrow(address account) public view returns (uint256) {
        uint256 col = collateral[account];
        return (col * spotPrice() * MAX_LTV_BPS) / (1e18 * 10_000);
    }

    function borrow(uint256 amount) external {
        require(amount <= maxBorrow(msg.sender), "ltv");
        debt[msg.sender] += amount;
        token1.transfer(msg.sender, amount);
    }
}
