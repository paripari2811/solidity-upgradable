// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC1967Utils} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Utils.sol";
import {Initializable} from "@openzeppelin/contracts/proxy/utils/Initializable.sol";

/**
 * @title UUPSUpgradeable
 * @dev Base contract for UUPS (Universal Upgradeable Proxy Standard) implementations.
 *
 * UUPS vs Transparent Proxy:
 * ┌─────────────────────┬───────────────────────┬─────────────────────┐
 * │                     │ Transparent Proxy     │ UUPS                │
 * ├─────────────────────┼───────────────────────┼─────────────────────┤
 * │ Upgrade logic in    │ Proxy contract        │ Implementation      │
 * │ Proxy size          │ Larger                │ Minimal             │
 * │ Deploy cost         │ Higher                │ Lower               │
 * │ Upgrade cost        │ Same                  │ Same                │
 * │ Risk                │ Lower                 │ Can brick proxy     │
 * │ Admin handling      │ Proxy checks caller   │ Implementation does │
 * └─────────────────────┴───────────────────────┴─────────────────────┘
 *
 * CRITICAL: Every implementation MUST include upgrade functionality!
 * If you deploy an implementation without upgradeToAndCall, the proxy
 * becomes permanently stuck at that implementation.
 */
abstract contract UUPSUpgradeable is Initializable {
    /**
     * @dev The call is from an unauthorized context (not through delegatecall from proxy)
     */
    error UUPSUnauthorizedCallContext();

    /**
     * @dev The implementation address doesn't match the expected UUPS implementation
     */
    error UUPSUnsupportedProxiableUUID(bytes32 slot);

    /**
     * @dev Address of this contract instance (used to detect delegatecall context)
     */
    address private immutable __self = address(this);

    /**
     * @dev Slot for UUPS proxiable UUID (ERC1822)
     * keccak256("PROXIABLE") = 0xc5f16f0fcc639fa48a6947836d9850f504798523bf8c9a3a87d5876cf622bcf7
     */
    bytes32 internal constant IMPLEMENTATION_SLOT =
        0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    /**
     * @dev Check that the execution is being performed through a delegatecall
     * and that the execution context is a proxy contract with an implementation
     * pointing to self.
     */
    modifier onlyProxy() {
        _checkProxy();
        _;
    }

    /**
     * @dev Check that the execution is not being performed through a delegatecall.
     * Useful for functions that should only be called on the implementation.
     */
    modifier notDelegated() {
        _checkNotDelegated();
        _;
    }

    /**
     * @dev Implementation of the ERC1822 proxiableUUID function.
     * Returns the storage slot used for the implementation address.
     *
     * MUST return IMPLEMENTATION_SLOT to be compatible with ERC1967.
     */
    function proxiableUUID() external view virtual notDelegated returns (bytes32) {
        return IMPLEMENTATION_SLOT;
    }

    /**
     * @dev Upgrade the implementation of the proxy to `newImplementation`, and
     * call a function on the new implementation.
     *
     * IMPORTANT: Override `_authorizeUpgrade` to add access control!
     *
     * @param newImplementation Address of the new implementation
     * @param data Data to call on the new implementation (empty for no call)
     */
    function upgradeToAndCall(address newImplementation, bytes memory data) public payable virtual onlyProxy {
        _authorizeUpgrade(newImplementation);
        _upgradeToAndCallUUPS(newImplementation, data);
    }

    /**
     * @dev Reverts if not executed via delegatecall from a proxy.
     */
    function _checkProxy() internal view virtual {
        if (address(this) == __self) {
            revert UUPSUnauthorizedCallContext();
        }
        if (ERC1967Utils.getImplementation() != __self) {
            revert UUPSUnauthorizedCallContext();
        }
    }

    /**
     * @dev Reverts if executed via delegatecall.
     */
    function _checkNotDelegated() internal view virtual {
        if (address(this) != __self) {
            revert UUPSUnauthorizedCallContext();
        }
    }

    /**
     * @dev Perform the upgrade with UUPS-specific checks.
     */
    function _upgradeToAndCallUUPS(address newImplementation, bytes memory data) private {
        // Check new implementation is UUPS compatible
        try UUPSUpgradeable(newImplementation).proxiableUUID() returns (bytes32 slot) {
            if (slot != IMPLEMENTATION_SLOT) {
                revert UUPSUnsupportedProxiableUUID(slot);
            }
            ERC1967Utils.upgradeToAndCall(newImplementation, data);
        } catch {
            // If call fails, it's not a valid UUPS implementation
            revert ERC1967Utils.ERC1967InvalidImplementation(newImplementation);
        }
    }

    /**
     * @dev Override this function to add access control to upgrades.
     *
     * Example:
     * ```
     * function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
     * ```
     *
     * CRITICAL: If you don't restrict this, anyone can upgrade your contract!
     */
    function _authorizeUpgrade(address newImplementation) internal virtual;
}
