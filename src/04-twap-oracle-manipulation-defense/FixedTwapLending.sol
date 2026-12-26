// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { TwapOracle } from "./TwapOracle.sol";
import { IERC20 } from "forge-std/interfaces/IERC20.sol";

/// @title FixedTwapLending
/// @notice Lends against collateral using TWAP with minimum window and spot deviation guardrails.
contract FixedTwapLending {
    TwapOracle public immutable oracle;
    IERC20 public immutable token0;
    IERC20 public immutable token1;

    mapping(address => uint256) public collateral;
    mapping(address => uint256) public debt;

    uint256 public constant MAX_LTV_BPS = 7500;
    uint256 public constant MAX_SPOT_DEVIATION_BPS = 500; // 5% max spot vs TWAP deviation

    constructor(TwapOracle oracle_) {
        oracle = oracle_;
        token0 = oracle.amm().token0();
        token1 = oracle.amm().token1();
    }

    function depositCollateral(uint256 amount) external {
        collateral[msg.sender] += amount;
        token0.transferFrom(msg.sender, address(this), amount);
    }

    function _sanitizedPrice() internal view returns (uint256) {
        uint256 twap = oracle.twapSinceLastUpdate();
        uint256 spot = oracle.amm().spotPrice1e18();
        uint256 deviation = spot > twap ? spot - twap : twap - spot;
        require(deviation * 10_000 / twap <= MAX_SPOT_DEVIATION_BPS, "deviation");
        return twap;
    }

    function maxBorrow(address account) public view returns (uint256) {
        uint256 col = collateral[account];
        return (col * _sanitizedPrice() * MAX_LTV_BPS) / (1e18 * 10_000);
    }

    function borrow(uint256 amount) external {
        require(amount <= maxBorrow(msg.sender), "ltv");
        debt[msg.sender] += amount;
        token1.transfer(msg.sender, amount);
    }
}
