// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/// @title TransientStorage
/// @notice EIP-1153 transient storage helpers (`tstore` / `tload`).
library TransientStorage {
    function tstore(bytes32 slot, uint256 value) internal {
        assembly {
            tstore(slot, value)
        }
    }

    function tload(bytes32 slot) internal view returns (uint256 value) {
        assembly {
            value := tload(slot)
        }
    }
}
