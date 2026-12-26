// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

/// @title ReentrancyGuard
/// @notice Simple mutex for state-changing pool operations and read-only reentrancy guards.
abstract contract ReentrancyGuard {
    uint256 private constant _NOT_ENTERED = 1;
    uint256 private constant _ENTERED = 2;

    uint256 private _status;

    error ReentrancyGuardReentrant();

    constructor() {
        _status = _NOT_ENTERED;
    }

    modifier nonReentrant() {
        if (_status == _ENTERED) revert ReentrancyGuardReentrant();
        _status = _ENTERED;
        _;
        _status = _NOT_ENTERED;
    }

    function _isLocked() internal view returns (bool) {
        return _status == _ENTERED;
    }

    function checkNotLocked() public view {
        if (_isLocked()) revert ReentrancyGuardReentrant();
    }
}
