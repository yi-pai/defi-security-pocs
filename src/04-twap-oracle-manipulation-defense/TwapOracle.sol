// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { SimpleAmm } from "./SimpleAmm.sol";

/// @title TwapOracle
/// @notice Cumulative TWAP oracle with a minimum observation window between safe reads.
contract TwapOracle {
    SimpleAmm public immutable amm;

    uint256 public priceCumulativeLast;
    uint32 public blockTimestampLast;
    uint32 public constant MIN_WINDOW = 30 minutes;

    constructor(SimpleAmm amm_) {
        amm = amm_;
        blockTimestampLast = uint32(block.timestamp);
    }

    function update() public {
        uint32 nowTs = uint32(block.timestamp);
        uint32 elapsed = nowTs - blockTimestampLast;
        if (elapsed == 0) return;
        uint256 price = amm.spotPrice1e18();
        priceCumulativeLast += price * elapsed;
        blockTimestampLast = nowTs;
    }

    /// @notice TWAP of spot price since the last committed snapshot (includes current open interval).
    function twapSinceLastUpdate() external view returns (uint256) {
        uint32 nowTs = uint32(block.timestamp);
        uint32 elapsed = nowTs - blockTimestampLast;
        require(elapsed >= MIN_WINDOW, "window");
        uint256 spot = amm.spotPrice1e18();
        return (priceCumulativeLast + spot * elapsed) / uint256(elapsed);
    }
}
