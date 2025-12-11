// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {LibDiamond} from "../libraries/LibDiamond.sol";

/**
 * @title OwnershipFacet
 * @dev Facet for diamond ownership management.
 */
contract OwnershipFacet {
    /**
     * @notice Transfer ownership of the diamond
     * @param newOwner The new owner address
     */
    function transferOwnership(address newOwner) external {
        LibDiamond.enforceIsContractOwner();
        LibDiamond.setContractOwner(newOwner);
    }

    /**
     * @notice Get the current owner
     * @return The owner address
     */
    function owner() external view returns (address) {
        return LibDiamond.contractOwner();
    }
}
