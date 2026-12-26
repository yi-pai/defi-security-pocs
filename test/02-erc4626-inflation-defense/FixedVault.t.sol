// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import { Test } from "forge-std/Test.sol";
import { ERC20Mintable } from "../../src/02-erc4626-inflation-defense/ERC20Mintable.sol";
import { FixedVault } from "../../src/02-erc4626-inflation-defense/FixedVault.sol";

contract FixedVaultTest is Test {
    ERC20Mintable asset;
    FixedVault vault;

    address attacker = makeAddr("attacker");
    address victim = makeAddr("victim");

    function setUp() public {
        asset = new ERC20Mintable("Underlying", "UND", 18);
        vault = new FixedVault(asset, "Fixed Vault", "fVAULT");
    }

    function test_virtualOffset_preventsZeroShareMint() public {
        uint256 seed = 1;
        uint256 donation = 10_000 ether;

        asset.mint(attacker, seed + donation);
        vm.startPrank(attacker);
        asset.approve(address(vault), type(uint256).max);
        vault.deposit(seed, attacker);
        asset.transfer(address(vault), donation);
        vm.stopPrank();

        asset.mint(victim, 9_999 ether);
        vm.startPrank(victim);
        asset.approve(address(vault), type(uint256).max);
        uint256 victimShares = vault.deposit(9_999 ether, victim);
        vm.stopPrank();

        assertGt(victimShares, 0, "virtual shares protect victim from rounding to zero");
        assertGt(vault.convertToAssets(victimShares), 0);
    }

    function testFuzz_depositAlwaysMintsPositiveShares(uint256 victimDeposit, uint256 donation) public {
        donation = bound(donation, 1, 100 ether);
        victimDeposit = bound(victimDeposit, 1 ether, 1e24);

        asset.mint(attacker, 1 + donation);
        vm.startPrank(attacker);
        asset.approve(address(vault), type(uint256).max);
        vault.deposit(1, attacker);
        asset.transfer(address(vault), donation);
        vm.stopPrank();

        asset.mint(victim, victimDeposit);
        vm.startPrank(victim);
        asset.approve(address(vault), type(uint256).max);
        uint256 shares = vault.deposit(victimDeposit, victim);
        vm.stopPrank();

        assertGt(shares, 0, "virtual offset should mint non-zero shares");
        assertGe(vault.convertToAssets(shares), victimDeposit / 2, "victim keeps meaningful economic claim");
    }
}
