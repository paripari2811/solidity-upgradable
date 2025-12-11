// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {LibBoxStorage} from "../libraries/LibBoxStorage.sol";

/**
 * @title BoxFacetV1
 * @dev First version of Box functionality as a Diamond facet.
 *
 * Functions:
 * - initializeBox(uint256): Initialize the box value
 * - store(uint256): Store a new value
 * - retrieve(): Get the current value
 * - boxVersion(): Get facet version
 *
 * All functions use LibBoxStorage to access diamond storage.
 */
contract BoxFacetV1 {
    /// @dev Emitted when the stored value changes
    event ValueChanged(uint256 newValue);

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
        bs.initialized = true;
        emit ValueChanged(initialValue);
    }

    /**
     * @notice Store a new value
     * @param newValue The value to store
     */
    function store(uint256 newValue) external {
        LibBoxStorage.BoxStorage storage bs = LibBoxStorage.boxStorage();
        bs.value = newValue;
        emit ValueChanged(newValue);
    }

    /**
     * @notice Get the current stored value
     * @return The stored value
     */
    function retrieve() external view returns (uint256) {
        return LibBoxStorage.boxStorage().value;
    }

    /**
     * @notice Get the version of this facet
     * @return Version string
     */
    function boxVersion() external pure returns (string memory) {
        return "1.0.0";
    }
}
