// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "@openzeppelin/contracts/proxy/utils/Initializable.sol";

/**
 * @title BoxV2
 * @dev Second version of the Box contract - adds increment functionality.
 *
 * Storage layout rules for upgrades:
 * 1. NEVER change the order of existing variables
 * 2. NEVER change the type of existing variables
 * 3. NEVER remove existing variables
 * 4. Only ADD new variables at the end
 *
 * In this upgrade:
 * - _value stays at slot 0 (preserved from V1)
 * - _lastUpdatedBy is added at slot 1 (new in V2)
 */
contract BoxV2 is Initializable {
    /// @dev Storage slot 0: the stored value (same as V1)
    uint256 private _value;

    /// @dev Storage slot 1: tracks who last updated the value (new in V2)
    address private _lastUpdatedBy;

    /// @dev Emitted when the stored value changes
    event ValueChanged(uint256 newValue, address updatedBy);

    /**
     * @dev Initializes the contract.
     * Note: This should only be called if deploying V2 fresh, not when upgrading from V1.
     * @param initialValue The initial value to store
     */
    function initialize(uint256 initialValue) public initializer {
        _value = initialValue;
        _lastUpdatedBy = msg.sender;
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
}
