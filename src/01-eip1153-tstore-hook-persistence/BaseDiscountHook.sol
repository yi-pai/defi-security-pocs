// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { IHooks } from "./IHooks.sol";
import { OVERRIDE_FEE_FLAG, PoolKey, SwapParams } from "./Types.sol";
import { TransientStorage } from "./TransientStorage.sol";

/// @title BaseDiscountHook
/// @notice Shared whitelist discount logic for vulnerable and fixed hook implementations.
abstract contract BaseDiscountHook is IHooks {
    bytes32 internal constant FEE_SLOT = keccak256("hook.discount.unscoped");

    mapping(address => bool) public feeDiscountWhitelist;

    uint24 public constant DISCOUNT_FEE = 0;
    uint24 public constant DEFAULT_SWAP_FEE = 3000; // 0.30%

    error NotWhitelisted();

    function setWhitelist(address account, bool allowed) external {
        feeDiscountWhitelist[account] = allowed;
    }

    function _applyDiscount(address sender, PoolKey calldata key)
        internal
        returns (bytes4 selector, uint256 beforeSwapDelta, uint256 feeOverride)
    {
        if (feeDiscountWhitelist[sender]) {
            _setDiscountFlag(key);
            feeOverride = OVERRIDE_FEE_FLAG | uint256(DISCOUNT_FEE);
        }
        selector = IHooks.beforeSwap.selector;
        beforeSwapDelta = 0;
    }

    function _readDiscountActive(PoolKey calldata key) internal view returns (bool) {
        return _loadDiscountFlag(key) != 0;
    }

    function beforeSwap(address sender, PoolKey calldata key, SwapParams calldata)
        external
        override
        returns (bytes4 selector, uint256 beforeSwapDelta, uint256 feeOverride)
    {
        if (_readDiscountActive(key)) {
            selector = IHooks.beforeSwap.selector;
            beforeSwapDelta = 0;
            feeOverride = OVERRIDE_FEE_FLAG | uint256(DISCOUNT_FEE);
            return (selector, beforeSwapDelta, feeOverride);
        }
        return _applyDiscount(sender, key);
    }

    function afterSwap(address sender, PoolKey calldata key, SwapParams calldata, int256)
        external
        virtual
        override
        returns (bytes4 selector, int128 afterSwapDelta)
    {
        _clearDiscountFlag(key);
        selector = IHooks.afterSwap.selector;
        afterSwapDelta = 0;
        sender;
    }

    function _setDiscountFlag(PoolKey calldata key) internal virtual;

    function _loadDiscountFlag(PoolKey calldata key) internal view virtual returns (uint256);

    function _clearDiscountFlag(PoolKey calldata key) internal virtual;
}
