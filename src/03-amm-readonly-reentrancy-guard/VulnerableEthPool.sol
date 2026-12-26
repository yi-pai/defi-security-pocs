// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { ReentrancyGuard } from "./ReentrancyGuard.sol";

/// @title VulnerableEthPool
/// @notice ETH/LP pool that sends ETH before burning LP shares; `getVirtualPrice` is unguarded (read-only reentrancy).
contract VulnerableEthPool is ReentrancyGuard {
    uint256 public totalLpSupply;
    uint256 public ethReserve;

    mapping(address => uint256) public lpBalance;

    event LiquidityAdded(address indexed account, uint256 ethIn, uint256 lpMinted);
    event LiquidityRemoved(address indexed account, uint256 ethOut, uint256 lpBurned);

    function addLiquidity() external payable nonReentrant returns (uint256 lpMinted) {
        require(msg.value > 0, "zero");
        if (totalLpSupply == 0) {
            lpMinted = msg.value;
        } else {
            lpMinted = (msg.value * totalLpSupply) / ethReserve;
        }
        ethReserve += msg.value;
        totalLpSupply += lpMinted;
        lpBalance[msg.sender] += lpMinted;
        emit LiquidityAdded(msg.sender, msg.value, lpMinted);
    }

    /// @dev BUG: external ETH transfer occurs before LP burn and reserve update.
    function removeLiquidity(uint256 lpAmount) public virtual nonReentrant returns (uint256 ethOut) {
        require(lpAmount > 0 && lpBalance[msg.sender] >= lpAmount, "lp");
        ethOut = (lpAmount * ethReserve) / totalLpSupply;

        (bool sent,) = msg.sender.call{ value: ethOut }("");
        require(sent, "eth");

        lpBalance[msg.sender] -= lpAmount;
        totalLpSupply -= lpAmount;
        ethReserve -= ethOut;

        emit LiquidityRemoved(msg.sender, ethOut, lpAmount);
    }

    /// @notice Virtual price used as an oracle (higher == more valuable LP).
    function getVirtualPrice() public view virtual returns (uint256) {
        if (totalLpSupply == 0) return 1e18;
        return (ethReserve * 1e18) / totalLpSupply;
    }
}
