// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { IHooks } from "./IHooks.sol";
import { OVERRIDE_FEE_FLAG, PoolKey, SwapParams } from "./Types.sol";

/// @title PoolManager
/// @notice Minimal flash-accounting harness: one `unlock()` session can nest multiple `swap()` calls.
interface IUnlockCallback {
    function unlockCallback(bytes calldata data) external returns (bytes memory);
}

/// @dev Simplified manager that records fees charged per swap for assertions in tests.
contract PoolManager {
    error ManagerLocked();
    error CallbackFailed(bytes reason);

    bool public unlocked;
    uint256 public lastSwapFeeBps;
    uint256 public totalFeesCollected;

    event SwapExecuted(address indexed caller, address indexed hooks, uint256 feeBps, int256 nominalDelta);

    modifier onlyUnlocked() {
        if (!unlocked) revert ManagerLocked();
        _;
    }

    function unlock(bytes calldata data) external returns (bytes memory result) {
        if (unlocked) revert ManagerLocked();
        unlocked = true;
        (bool ok, bytes memory ret) =
            msg.sender.call(abi.encodeWithSelector(IUnlockCallback.unlockCallback.selector, data));
        unlocked = false;
        if (!ok) {
            if (ret.length == 0) revert CallbackFailed(ret);
            assembly {
                revert(add(ret, 32), mload(ret))
            }
        }
        result = ret;
    }

    /// @notice Execute a single hop; `PoolKey.hooks` may override the fee via EIP-1153 transient state.
    function swap(PoolKey memory key, SwapParams memory params) external onlyUnlocked returns (int256 delta) {
        uint24 baseFee = key.fee;
        uint256 feeOverride;
        if (key.hooks != address(0)) {
            (,, feeOverride) = IHooks(key.hooks).beforeSwap(msg.sender, key, params);
        }

        uint256 appliedFeeBps = baseFee;
        if ((feeOverride & OVERRIDE_FEE_FLAG) != 0) {
            appliedFeeBps = uint24(feeOverride & 0x3FFFFF);
        }

        delta = params.amountSpecified;
        uint256 feeAmount = (uint256(params.amountSpecified > 0 ? params.amountSpecified : -params.amountSpecified))
            * appliedFeeBps / 1_000_000;
        lastSwapFeeBps = appliedFeeBps;
        totalFeesCollected += feeAmount;

        if (key.hooks != address(0)) {
            IHooks(key.hooks).afterSwap(msg.sender, key, params, delta);
        }

        emit SwapExecuted(msg.sender, key.hooks, appliedFeeBps, delta);
    }
}
