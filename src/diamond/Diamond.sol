// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {LibDiamond} from "./libraries/LibDiamond.sol";
import {IDiamond} from "./interfaces/IDiamond.sol";
import {IDiamondLoupe} from "./interfaces/IDiamond.sol";
import {IDiamondCut} from "./interfaces/IDiamond.sol";
import {IERC165} from "./interfaces/IDiamond.sol";

/**
 * @title Diamond
 * @dev Implementation of EIP-2535 Diamond Standard.
 *
 * The Diamond is a proxy that can delegate calls to multiple implementation
 * contracts (facets) based on function selectors.
 *
 * Key concepts:
 * - Facet: A contract containing functions that the diamond can use
 * - Selector: First 4 bytes of function signature (msg.sig)
 * - Diamond Cut: Operation to add/replace/remove functions
 * - Diamond Loupe: Functions to inspect the diamond structure
 *
 * Flow:
 * 1. User calls function on Diamond address
 * 2. Diamond looks up selector in mapping
 * 3. Diamond delegatecalls to the facet that handles that selector
 * 4. Facet executes using Diamond's storage context
 */
contract Diamond {
    /**
     * @dev Initialize the diamond with owner and initial facets.
     * @param owner The owner who can perform diamond cuts
     * @param diamondCut Initial facets to add
     */
    constructor(address owner, IDiamond.FacetCut[] memory diamondCut) payable {
        LibDiamond.setContractOwner(owner);
        LibDiamond.diamondCut(diamondCut, address(0), "");

        // Add ERC165 interface support
        LibDiamond.DiamondStorage storage ds = LibDiamond.diamondStorage();
        ds.supportedInterfaces[type(IERC165).interfaceId] = true;
        ds.supportedInterfaces[type(IDiamondCut).interfaceId] = true;
        ds.supportedInterfaces[type(IDiamondLoupe).interfaceId] = true;
    }

    /**
     * @dev Fallback function that delegates calls to facets.
     *
     * This is where the magic happens:
     * 1. Look up the facet address for msg.sig (function selector)
     * 2. If found, delegatecall to that facet
     * 3. Return or revert based on the facet's response
     */
    fallback() external payable {
        LibDiamond.DiamondStorage storage ds = LibDiamond.diamondStorage();

        // Get facet address from selector
        address facet = ds.facetAddressAndSelectorPosition[msg.sig].facetAddress;

        if (facet == address(0)) {
            revert FunctionNotFound(msg.sig);
        }

        // Delegatecall to facet
        assembly {
            // Copy calldata to memory
            calldatacopy(0, 0, calldatasize())

            // Delegatecall to facet
            let result := delegatecall(gas(), facet, 0, calldatasize(), 0, 0)

            // Copy return data to memory
            returndatacopy(0, 0, returndatasize())

            // Return or revert based on result
            switch result
            case 0 {
                revert(0, returndatasize())
            }
            default {
                return(0, returndatasize())
            }
        }
    }

    /**
     * @dev Receive ether
     */
    receive() external payable {}

    /// @dev Function selector not found in any facet
    error FunctionNotFound(bytes4 selector);
}
