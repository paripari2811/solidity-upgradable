// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "@openzeppelin/contracts/proxy/utils/Initializable.sol";

/**
 * @title BoxV2Beacon
 * @dev Second version of Box for Beacon Proxy pattern.
 *
 * Storage layout (preserved from V1, new variables at end):
 * - Slot 0: _value (uint256) - same as V1
 * - Slot 1: _owner (address) - same as V1
 * - Slot 2: _lastUpdatedBy (address) - NEW in V2
 *
 * New features:
 * - increment() function
 * - lastUpdatedBy() tracking
 */
contract BoxV2Beacon is Initializable {
    /// @dev Storage slot 0: the stored value (same as V1)
    uint256 private _value;

    /// @dev Storage slot 1: contract owner (same as V1)
    address private _owner;

    /// @dev Storage slot 2: tracks who last updated (new in V2)
    address private _lastUpdatedBy;

    /// @dev Emitted when the stored value changes
    event ValueChanged(uint256 newValue, address updatedBy);

    /// @dev Emitted when ownership is transferred
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    /// @dev Caller is not the owner
    error NotOwner();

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
        _value = initialValue;
        _owner = initialOwner;
        _lastUpdatedBy = initialOwner;
    }

    /**
     * @dev Modifier to check if caller is owner.
     */
    modifier onlyOwner() {
        if (msg.sender != _owner) revert NotOwner();
        _;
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
     * @dev Returns the owner address.
     */
    function owner() public view returns (address) {
        return _owner;
    }

    /**
     * @dev Transfers ownership to a new address.
     */
    function transferOwnership(address newOwner) public onlyOwner {
        address oldOwner = _owner;
        _owner = newOwner;
        emit OwnershipTransferred(oldOwner, newOwner);
    }

    /**
     * @dev Returns the version of this implementation.
     */
    function version() public pure virtual returns (string memory) {
        return "2.0.0";
    }
}
