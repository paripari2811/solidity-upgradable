// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {UUPSUpgradeable} from "./proxy/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "./utils/OwnableUpgradeable.sol";

/**
 * @title BoxV1UUPS
 * @dev First version of the Box contract using UUPS pattern.
 *
 * Key differences from Transparent Proxy version:
 * 1. Inherits from UUPSUpgradeable (contains upgrade logic)
 * 2. Must implement _authorizeUpgrade (access control for upgrades)
 * 3. If this contract didn't have upgrade logic, proxy would be stuck!
 *
 * Storage layout (must be preserved in V2):
 * - Slot 0: _value (uint256)
 * - Slot 1: _owner (address) - from OwnableUpgradeable
 */
contract BoxV1UUPS is UUPSUpgradeable, OwnableUpgradeable {
    /// @dev Storage slot 0: the stored value
    uint256 private _value;

    /// @dev Emitted when the stored value changes
    event ValueChanged(uint256 newValue);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @dev Initializes the contract with an initial value and owner.
     * @param initialValue The initial value to store
     * @param initialOwner The address that will own this contract
     */
    function initialize(uint256 initialValue, address initialOwner) public initializer {
        __Ownable_init(initialOwner);
        _value = initialValue;
    }

    /**
     * @dev Stores a new value.
     * @param newValue The value to store
     */
    function store(uint256 newValue) public {
        _value = newValue;
        emit ValueChanged(newValue);
    }

    /**
     * @dev Returns the current stored value.
     */
    function retrieve() public view returns (uint256) {
        return _value;
    }

    /**
     * @dev Returns the version of this implementation.
     */
    function version() public pure virtual returns (string memory) {
        return "1.0.0";
    }

    /**
     * @dev Required override for UUPS - restricts upgrades to owner only.
     * CRITICAL: Without this restriction, anyone could upgrade the contract!
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
}
