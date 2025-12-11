// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title UpgradeableBeacon
 * @dev A beacon contract that stores the implementation address for multiple proxies.
 *
 * Beacon Pattern Overview:
 * ┌─────────────┐     ┌─────────────┐     ┌─────────────┐
 * │ BeaconProxy │     │ BeaconProxy │     │ BeaconProxy │
 * │   (User A)  │     │   (User B)  │     │   (User C)  │
 * └──────┬──────┘     └──────┬──────┘     └──────┬──────┘
 *        │                   │                   │
 *        └───────────────────┼───────────────────┘
 *                            ▼
 *                   ┌─────────────────┐
 *                   │ UpgradeableBeacon│
 *                   │ (impl address)  │
 *                   └────────┬────────┘
 *                            │
 *                            ▼
 *                   ┌─────────────────┐
 *                   │ Implementation  │
 *                   │   (BoxV1/V2)    │
 *                   └─────────────────┘
 *
 * Benefits:
 * - Upgrade once, ALL proxies update simultaneously
 * - Gas efficient for many proxy instances
 * - Great for factory patterns (one beacon, many user contracts)
 *
 * Use cases:
 * - NFT collections (each token has its own proxy)
 * - User vaults (each user has their own proxy)
 * - Game characters (each character is a proxy)
 */
contract UpgradeableBeacon is Ownable {
    /// @dev The current implementation address
    address private _implementation;

    /// @dev Emitted when the implementation is upgraded
    event Upgraded(address indexed implementation);

    /// @dev The implementation address is not a contract
    error BeaconInvalidImplementation(address implementation);

    /**
     * @dev Sets the initial implementation and owner.
     * @param implementation_ Address of the initial implementation
     * @param initialOwner Address of the beacon owner (can upgrade)
     */
    constructor(address implementation_, address initialOwner) Ownable(initialOwner) {
        _setImplementation(implementation_);
    }

    /**
     * @dev Returns the current implementation address.
     */
    function implementation() public view returns (address) {
        return _implementation;
    }

    /**
     * @dev Upgrades the beacon to a new implementation.
     *
     * Requirements:
     * - Caller must be the owner
     * - New implementation must be a contract
     *
     * Emits an {Upgraded} event.
     *
     * @param newImplementation Address of the new implementation
     */
    function upgradeTo(address newImplementation) public onlyOwner {
        _setImplementation(newImplementation);
    }

    /**
     * @dev Sets the implementation address.
     * @param newImplementation Address of the new implementation
     */
    function _setImplementation(address newImplementation) private {
        if (newImplementation.code.length == 0) {
            revert BeaconInvalidImplementation(newImplementation);
        }
        _implementation = newImplementation;
        emit Upgraded(newImplementation);
    }
}
