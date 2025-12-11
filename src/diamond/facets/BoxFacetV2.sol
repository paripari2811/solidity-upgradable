// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {LibBoxStorage} from "../libraries/LibBoxStorage.sol";

/**
 * @title BoxFacetV2
 * @dev Second version of Box functionality as a Diamond facet.
 *
 * V2 can be used to:
 * 1. REPLACE existing functions (store, retrieve, boxVersion)
 * 2. ADD new functions (increment, lastUpdatedBy)
 *
 * Changes from V1:
 * - store() now tracks who updated
 * - Added increment() function
 * - Added lastUpdatedBy() function
 * - Updated version to 2.0.0
 */
contract BoxFacetV2 {
    /// @dev Emitted when the stored value changes (enhanced with updater)
    event ValueChanged(uint256 newValue, address updatedBy);

    /// @dev Box already initialized
    error BoxAlreadyInitialized();

    /**
     * @notice Initialize the box with an initial value
     * @param initialValue The initial value to store
     */
    function initializeBox(uint256 initialValue) external {
        LibBoxStorage.BoxStorage storage bs = LibBoxStorage.boxStorage();

        if (bs.initialized) {
            revert BoxAlreadyInitialized();
        }

        bs.value = initialValue;
        bs.lastUpdatedBy = msg.sender;
        bs.initialized = true;
        emit ValueChanged(initialValue, msg.sender);
    }

    /**
     * @notice Store a new value (V2: tracks updater)
     * @param newValue The value to store
     */
    function store(uint256 newValue) external {
        LibBoxStorage.BoxStorage storage bs = LibBoxStorage.boxStorage();
        bs.value = newValue;
        bs.lastUpdatedBy = msg.sender;
        emit ValueChanged(newValue, msg.sender);
    }

    /**
     * @notice Get the current stored value
     * @return The stored value
     */
    function retrieve() external view returns (uint256) {
        return LibBoxStorage.boxStorage().value;
    }

    /**
     * @notice Increment the stored value by 1 (NEW in V2)
     */
    function increment() external {
        LibBoxStorage.BoxStorage storage bs = LibBoxStorage.boxStorage();
        bs.value += 1;
        bs.lastUpdatedBy = msg.sender;
        emit ValueChanged(bs.value, msg.sender);
    }

    /**
     * @notice Get who last updated the value (NEW in V2)
     * @return The address that last updated
     */
    function lastUpdatedBy() external view returns (address) {
        return LibBoxStorage.boxStorage().lastUpdatedBy;
    }

    /**
     * @notice Get the version of this facet
     * @return Version string
     */
    function boxVersion() external pure returns (string memory) {
        return "2.0.0";
    }
}
