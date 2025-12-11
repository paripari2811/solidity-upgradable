// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IDiamondLoupe, IERC165} from "../interfaces/IDiamond.sol";
import {LibDiamond} from "../libraries/LibDiamond.sol";

/**
 * @title DiamondLoupeFacet
 * @dev Facet for introspecting the diamond structure.
 *
 * "Loupe" is a jeweler's magnifying glass - these functions let you
 * inspect the diamond's facets and functions.
 *
 * Provides:
 * - List all facets and their functions
 * - Look up which facet handles a specific function
 * - ERC165 interface support checking
 */
contract DiamondLoupeFacet is IDiamondLoupe, IERC165 {
    /**
     * @notice Gets all facets and their selectors
     * @return facets_ Array of Facet structs
     */
    function facets() external view override returns (Facet[] memory facets_) {
        LibDiamond.DiamondStorage storage ds = LibDiamond.diamondStorage();

        uint256 numFacets = ds.facetAddresses.length;
        facets_ = new Facet[](numFacets);

        for (uint256 i = 0; i < numFacets; i++) {
            address facetAddr = ds.facetAddresses[i];
            facets_[i].facetAddress = facetAddr;
            facets_[i].functionSelectors = ds.facetFunctionSelectors[facetAddr];
        }
    }

    /**
     * @notice Gets all selectors for a specific facet
     * @param facet The facet address
     * @return facetFunctionSelectors_ Array of selectors
     */
    function facetFunctionSelectors(address facet)
        external view override
        returns (bytes4[] memory facetFunctionSelectors_)
    {
        LibDiamond.DiamondStorage storage ds = LibDiamond.diamondStorage();
        facetFunctionSelectors_ = ds.facetFunctionSelectors[facet];
    }

    /**
     * @notice Gets all facet addresses
     * @return facetAddresses_ Array of facet addresses
     */
    function facetAddresses() external view override returns (address[] memory facetAddresses_) {
        LibDiamond.DiamondStorage storage ds = LibDiamond.diamondStorage();
        facetAddresses_ = ds.facetAddresses;
    }

    /**
     * @notice Gets the facet that handles a specific selector
     * @param functionSelector The selector to look up
     * @return facetAddress_ The facet address (address(0) if not found)
     */
    function facetAddress(bytes4 functionSelector)
        external view override
        returns (address facetAddress_)
    {
        LibDiamond.DiamondStorage storage ds = LibDiamond.diamondStorage();
        facetAddress_ = ds.facetAddressAndSelectorPosition[functionSelector].facetAddress;
    }

    /**
     * @notice Query if the diamond implements an interface
     * @param interfaceId The interface identifier
     * @return True if supported
     */
    function supportsInterface(bytes4 interfaceId) external view override returns (bool) {
        LibDiamond.DiamondStorage storage ds = LibDiamond.diamondStorage();
        return ds.supportedInterfaces[interfaceId];
    }
}
