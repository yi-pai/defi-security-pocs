// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { VulnerableVault } from "./VulnerableVault.sol";
import { IERC20 } from "forge-std/interfaces/IERC20.sol";

/// @title FixedVault
/// @notice ERC4626 vault with virtual-share / virtual-asset inflation offset (OpenZeppelin-style `_decimalsOffset`).
contract FixedVault is VulnerableVault {
    constructor(IERC20 asset_, string memory name_, string memory symbol_) VulnerableVault(asset_, name_, symbol_) { }

    /// @notice Number of decimal places of precision added to virtual shares/assets (10**offset).
    function _decimalsOffset() internal pure returns (uint8) {
        return 3;
    }

    function convertToShares(uint256 assets) public view override returns (uint256) {
        uint256 supply = totalSupply;
        return (assets * (supply + 10 ** _decimalsOffset())) / (totalAssets() + 1);
    }

    function convertToAssets(uint256 shares) public view override returns (uint256) {
        uint256 supply = totalSupply;
        return (shares * (totalAssets() + 1)) / (supply + 10 ** _decimalsOffset());
    }
}
