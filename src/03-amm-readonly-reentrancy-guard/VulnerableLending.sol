// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { VulnerableEthPool } from "./VulnerableEthPool.sol";

/// @title VulnerableLending
/// @notice Allows borrowing against LP collateral priced via `getVirtualPrice()` (vulnerable to stale reads).
contract VulnerableLending {
    VulnerableEthPool public immutable pool;

    mapping(address => uint256) public debt;

    constructor(VulnerableEthPool pool_) {
        pool = pool_;
    }

    function maxBorrow(address account) public view returns (uint256) {
        uint256 lp = pool.lpBalance(account);
        uint256 price = pool.getVirtualPrice();
        return (lp * price) / 1e18;
    }

    function borrow(uint256 amount) external {
        uint256 allowed = maxBorrow(msg.sender);
        require(amount <= allowed, "limit");
        debt[msg.sender] += amount;
        (bool sent,) = msg.sender.call{ value: amount }("");
        require(sent, "eth");
    }

    receive() external payable { }
}
