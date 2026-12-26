# DeFi Smart Contract Security — Test & Mitigation Suite

Foundry reference implementations for four common DeFi vulnerability classes. Each module ships a **vulnerable** contract (for reproducing the bug), a **fixed** production-oriented contract, and **Foundry tests** (unit + fuzz) that prove exploitability and mitigation.

## Toolchain

| Setting | Value |
|---------|--------|
| Solidity | `0.8.28` |
| EVM | `cancun` (EIP-1153 `tstore` / `tload`) |
| Framework | [Foundry](https://book.getfoundry.sh/) + `forge-std` |

```bash
forge fmt
forge build
forge test -vv
```

## Repository layout

```
src/
  01-eip1153-tstore-hook-persistence/
  02-erc4626-inflation-defense/
  03-amm-readonly-reentrancy-guard/
  04-twap-oracle-manipulation-defense/
test/   # mirrors src/ with exploit + defense tests
```

## Vulnerability & mitigation matrix

| Module | Vulnerability class | Vulnerable reference | Mitigation | Primary test signal |
|--------|---------------------|----------------------|------------|---------------------|
| `01-eip1153-tstore-hook-persistence` | Stale **EIP-1153** transient state across nested swaps in one `unlock()` | `VulnerableDiscountHook` — unscoped `tstore`, no `afterSwap` clear | `FixedDiscountHook` — per-`PoolId` slot, overwrite in `beforeSwap`, zero in `afterSwap` | Second hop pays **0% fee** without whitelist (bleed) vs **full pool fee** when scoped |
| `02-erc4626-inflation-defense` | **ERC-4626** first-depositor / donation **inflation** griefing | `VulnerableVault` — naive `assets * supply / totalAssets()` | `FixedVault` — virtual shares/assets via `_decimalsOffset()` | Victim mints **0 shares** vs **non-zero** shares + meaningful `convertToAssets` |
| `03-amm-readonly-reentrancy-guard` | **Read-only reentrancy** on LP **virtual price** during ETH withdrawal | `VulnerableEthPool` + `VulnerableLending` — ETH before accounting; unguarded `getVirtualPrice()` | `FixedEthPool` + `FixedLending` — CEI ordering; `checkNotLocked()` on price reads | Borrow against **stale** high virtual price vs **`ReentrancyGuardReentrant`** on misread |
| `04-twap-oracle-manipulation-defense` | **Spot / single-block** AMM oracle manipulation | `VulnerableSpotLending` — `reserve1 / reserve0` spot | `FixedTwapLending` + `TwapOracle` — cumulative TWAP, min window, spot deviation cap | Inflated **one-block** borrow vs **`deviation`** revert |

## Module 01 — EIP-1153 `unlock()` lifecycle (flash accounting)

Minimal `PoolManager` mimics Uniswap v4-style flash accounting: the pool is **locked** except inside `unlock()`. A router implements `unlockCallback` and may call `swap()` multiple times before the outer `unlock()` returns.

```mermaid
sequenceDiagram
    participant User
    participant Router
    participant PoolManager
    participant Hook

    User->>Router: execute(multi-hop data)
    Router->>PoolManager: unlock(data)
    Note over PoolManager: unlocked = true
    PoolManager->>Router: unlockCallback(data)
    loop Each hop
        Router->>PoolManager: swap(key, params)
        PoolManager->>Hook: beforeSwap(sender, key)
        Note over Hook: tstore discount flag (vulnerable: global, fixed: per PoolId)
        PoolManager->>Hook: afterSwap(...)
        Note over Hook: fixed: tstore(slot, 0); vulnerable: no clear
    end
    Router-->>PoolManager: return
    Note over PoolManager: unlocked = false
```

**Bug:** `VulnerableDiscountHook` sets `tstore(FEE_SLOT, 1)` for a whitelisted first hop but never clears it. A later hop in the **same transaction** reads `tload(FEE_SLOT) != 0` and returns `OVERRIDE_FEE_FLAG` with **0% fee** even when the swap sender is not whitelisted.

**Fix:** `FixedDiscountHook` uses `keccak256(abi.encode(poolId, "hook.discount"))`, unconditionally overwrites on whitelist entry, and `tstore(slot, 0)` in `_afterSwap()`.

### Targeted tests

```bash
forge test -vv --match-path 'test/01-eip1153-tstore-hook-persistence/*'
```

## Module 02 — ERC-4626 inflation

Demonstrates the classic **empty vault + donation** attack on naive share pricing, and the **virtual offset** mitigation pattern (aligned with OpenZeppelin ERC4626 hardening).

```bash
forge test -vv --match-path 'test/02-erc4626-inflation-defense/*'
```

## Module 03 — Read-only reentrancy

`VulnerableEthPool.removeLiquidity` sends ETH **before** burning LP supply / updating reserves. A attacker contract's `receive()` calls `VulnerableLending.maxBorrow()`, which reads an **inflated** `getVirtualPrice()`. `FixedEthPool` applies CEI and reverts price reads while the mutex is held.

```bash
forge test -vv --match-path 'test/03-amm-readonly-reentrancy-guard/*'
```

## Module 04 — TWAP oracle manipulation

`SimpleAmm` + `FlashLender` let an attacker move **spot** in one block; `VulnerableSpotLending` sizes loans from spot. `TwapOracle` maintains a cumulative price; `FixedTwapLending` requires a minimum TWAP window and rejects borrows when spot deviates more than **5%** from TWAP.

```bash
forge test -vv --match-path 'test/04-twap-oracle-manipulation-defense/*'
```

## Verified results (local)

Last run on Foundry `1.11.0`, Solc `0.8.28`:

```
Ran 6 test suites: 13 tests passed, 0 failed, 0 skipped
```

Representative gas (single call, `--gas-report`):

| Test | Approx. gas |
|------|-------------|
| `VulnerableDiscountHookTest.test_staleTransientDiscountBleedsIntoSecondHop_sameUnlock` | ~105k |
| `FixedDiscountHookTest.test_clearsTransientState_afterSwap_noBleed` | ~193k |
| `VulnerableVaultTest.test_firstDepositorInflation_griefsVictimToZeroShares` | ~427k |
| `FixedVaultTest.test_virtualOffset_preventsZeroShareMint` | ~445k |
| `ReadonlyReentrancyTest.test_vulnerableLending_mispricesDuringEthCallback` | ~1.17M |
| `TwapManipulationTest.test_vulnerableSpotLending_singleBlockSpotDistortion` | ~1.29M |

Fuzz campaigns: 256 runs each for `FixedDiscountHook` (no cross-pool bleed) and `FixedVault` (positive share mint under inflation griefing).

## Continuous integration

GitHub Actions workflow `.github/workflows/ci.yml` runs:

1. `forge fmt --check`
2. `forge build`
3. `forge test -vv`

## License

MIT — see [LICENSE](LICENSE).