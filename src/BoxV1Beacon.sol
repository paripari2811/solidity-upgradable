// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "@openzeppelin/contracts/proxy/utils/Initializable.sol";

/**
 * @title BoxV1Beacon
 * @dev First version of Box for Beacon Proxy pattern.
 *
 * Beacon implementations are simpler than UUPS:
 * - No upgrade logic needed in implementation
 * - Just needs to be Initializable
 * - Upgrade happens at the beacon level, not here
 *
 * Storage layout (must be preserved in V2):
 * - Slot 0: _value (uint256)
 * - Slot 1: _owner (address)
 */
contract BoxV1Beacon is Initializable {
    /// @dev Storage slot 0: the stored value
    uint256 private _value;

    /// @dev Storage slot 1: contract owner
    address private _owner;

    /// @dev Emitted when the stored value changes
    event ValueChanged(uint256 newValue);

    /// @dev Emitted when ownership is transferred
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    /// @dev Caller is not the owner
    error NotOwner();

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
        _value = initialValue;
        _owner = initialOwner;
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
        emit ValueChanged(newValue);
    }

    /**
     * @dev Returns the current stored value.
     */
    function retrieve() public view returns (uint256) {
        return _value;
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
        return "1.0.0";
    }
}
