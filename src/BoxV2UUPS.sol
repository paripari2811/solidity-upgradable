// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {UUPSUpgradeable} from "./proxy/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "./utils/OwnableUpgradeable.sol";

/**
 * @title BoxV2UUPS
 * @dev Second version of the Box contract using UUPS pattern.
 *
 * Storage layout (preserved from V1, new variables added at end):
 * - Slot 0: _value (uint256) - same as V1
 * - Slot 1: _owner (address) - from OwnableUpgradeable, same as V1
 * - Slot 2: _lastUpdatedBy (address) - NEW in V2
 *
 * New features in V2:
 * - increment() function
 * - lastUpdatedBy() tracking
 */
contract BoxV2UUPS is UUPSUpgradeable, OwnableUpgradeable {
    /// @dev Storage slot 0: the stored value (same as V1)
    uint256 private _value;

    /// @dev Storage slot 2: tracks who last updated the value (new in V2)
    /// Note: Slot 1 is used by OwnableUpgradeable for _owner
    address private _lastUpdatedBy;

    /// @dev Emitted when the stored value changes
    event ValueChanged(uint256 newValue, address updatedBy);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @dev Initializes the contract (for fresh deployments, not upgrades).
     * @param initialValue The initial value to store
     * @param initialOwner The address that will own this contract
     */
    function initialize(uint256 initialValue, address initialOwner) public initializer {
        __Ownable_init(initialOwner);
        _value = initialValue;
        _lastUpdatedBy = initialOwner;
    }

    /**
     * @dev Stores a new value.
     * @param newValue The value to store
     */
    function store(uint256 newValue) public {
        _value = newValue;
        _lastUpdatedBy = msg.sender;
        emit ValueChanged(newValue, msg.sender);
    }

    /**
     * @dev Returns the current stored value.
     */
    function retrieve() public view returns (uint256) {
        return _value;
    }

    /**
     * @dev Increments the stored value by 1 (new in V2).
     */
    function increment() public {
        _value += 1;
        _lastUpdatedBy = msg.sender;
        emit ValueChanged(_value, msg.sender);
    }

    /**
     * @dev Returns who last updated the value (new in V2).
     */
    function lastUpdatedBy() public view returns (address) {
        return _lastUpdatedBy;
    }

    /**
     * @dev Returns the version of this implementation.
     */
    function version() public pure virtual returns (string memory) {
        return "2.0.0";
    }

    /**
     * @dev Required override for UUPS - restricts upgrades to owner only.
     * CRITICAL: Must always include this in every version!
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
}
