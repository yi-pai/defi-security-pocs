// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { VulnerableEthPool } from "./VulnerableEthPool.sol";

/// @title FixedEthPool
/// @notice Applies Checks-Effects-Interactions ordering and blocks virtual price reads while locked.
contract FixedEthPool is VulnerableEthPool {
    function removeLiquidity(uint256 lpAmount) public override nonReentrant returns (uint256 ethOut) {
        require(lpAmount > 0 && lpBalance[msg.sender] >= lpAmount, "lp");
        ethOut = (lpAmount * ethReserve) / totalLpSupply;

        lpBalance[msg.sender] -= lpAmount;
        totalLpSupply -= lpAmount;
        ethReserve -= ethOut;

        emit LiquidityRemoved(msg.sender, ethOut, lpAmount);

        (bool sent, bytes memory returnData) = msg.sender.call{ value: ethOut }("");
        if (!sent) {
            if (returnData.length > 0) {
                assembly {
                    revert(add(returnData, 32), mload(returnData))
                }
            }
            revert("eth");
        }
    }

    function getVirtualPrice() public view override returns (uint256) {
        checkNotLocked();
        return super.getVirtualPrice();
    }
}
