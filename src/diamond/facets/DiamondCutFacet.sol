// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IDiamondCut} from "../interfaces/IDiamond.sol";
import {LibDiamond} from "../libraries/LibDiamond.sol";

/**
 * @title DiamondCutFacet
 * @dev Facet for adding, replacing, and removing functions.
 *
 * This facet provides the upgrade mechanism for the diamond.
 * Only the owner can perform diamond cuts.
 *
 * Operations:
 * - Add: Add new functions from a facet
 * - Replace: Replace existing functions with new implementations
 * - Remove: Remove functions (facet address must be address(0))
 */
contract DiamondCutFacet is IDiamondCut {
    /**
     * @notice Add/replace/remove any number of functions
     * @param _diamondCut Array of FacetCut structs
     * @param _init Address of contract to delegatecall after cut
     * @param _data Calldata to pass to init contract
     */
    function diamondCut(
        FacetCut[] calldata _diamondCut,
        address _init,
        bytes calldata _data
    ) external override {
        LibDiamond.enforceIsContractOwner();
        LibDiamond.diamondCut(_diamondCut, _init, _data);
    }
}
