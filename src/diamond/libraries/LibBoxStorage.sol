// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title LibBoxStorage
 * @dev Storage library for Box facets.
 *
 * Diamond Storage Pattern:
 * Each facet/feature uses its own storage struct at a unique position.
 * This prevents storage collisions between facets.
 *
 * Position = keccak256("diamond.storage.box") - 1
 */
library LibBoxStorage {
    /// @dev Storage position (keccak256("diamond.storage.box"))
    bytes32 constant BOX_STORAGE_POSITION = keccak256("diamond.storage.box");

    /// @dev Box storage structure
    struct BoxStorage {
        uint256 value;
        address lastUpdatedBy;
        bool initialized;
    }

    /**
     * @dev Get box storage
     */
    function boxStorage() internal pure returns (BoxStorage storage bs) {
        bytes32 position = BOX_STORAGE_POSITION;
        assembly {
            bs.slot := position
        }
    }
}
