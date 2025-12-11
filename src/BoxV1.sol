// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "@openzeppelin/contracts/proxy/utils/Initializable.sol";

/**
 * @title BoxV1
 * @dev First version of the Box contract - stores a single value.
 *
 * Important patterns for upgradeable contracts:
 * 1. Use Initializable instead of constructor
 * 2. Storage layout must be preserved in upgrades
 * 3. Never use selfdestruct
 * 4. Be careful with immutable variables
 */
contract BoxV1 is Initializable {
    /// @dev Storage slot for the value (must remain at slot 0 in V2)
    uint256 private _value;

    /// @dev Emitted when the stored value changes
    event ValueChanged(uint256 newValue);

    /**
     * @dev Initializes the contract (replaces constructor for proxied contracts).
     * @param initialValue The initial value to store
     */
    function initialize(uint256 initialValue) public initializer {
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
}
