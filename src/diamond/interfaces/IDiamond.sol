// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IDiamond
 * @dev Interface for Diamond standard events
 */
interface IDiamond {
    enum FacetCutAction {
        Add,      // Add new functions
        Replace,  // Replace existing functions
        Remove    // Remove functions
    }

    struct FacetCut {
        address facetAddress;           // Facet contract address
        FacetCutAction action;          // Add, Replace, or Remove
        bytes4[] functionSelectors;     // Function selectors to modify
    }

    /// @dev Emitted when facets are added, replaced, or removed
    event DiamondCut(FacetCut[] diamondCut, address init, bytes data);
}

/**
 * @title IDiamondCut
 * @dev Interface for diamond cut operations (add/replace/remove facets)
 */
interface IDiamondCut is IDiamond {
    /**
     * @notice Add/replace/remove any number of functions and optionally execute a function with delegatecall
     * @param diamondCut Array of FacetCut structs containing facet addresses and function selectors
     * @param init Address of contract to execute `data` on, or address(0) for no execution
     * @param data Function call data to execute on `init`, or empty for no execution
     */
    function diamondCut(
        FacetCut[] calldata diamondCut,
        address init,
        bytes calldata data
    ) external;
}

/**
 * @title IDiamondLoupe
 * @dev Interface for diamond introspection (EIP-2535)
 *
 * These functions allow anyone to see which facets and functions are available.
 * "Loupe" refers to a jeweler's magnifying glass used to inspect diamonds.
 */
interface IDiamondLoupe {
    struct Facet {
        address facetAddress;
        bytes4[] functionSelectors;
    }

    /// @notice Gets all facet addresses and their function selectors
    /// @return facets_ Array of Facet structs
    function facets() external view returns (Facet[] memory facets_);

    /// @notice Gets all function selectors supported by a specific facet
    /// @param facet The facet address
    /// @return facetFunctionSelectors_ Array of function selectors
    function facetFunctionSelectors(address facet)
        external view returns (bytes4[] memory facetFunctionSelectors_);

    /// @notice Gets all facet addresses used by the diamond
    /// @return facetAddresses_ Array of facet addresses
    function facetAddresses() external view returns (address[] memory facetAddresses_);

    /// @notice Gets the facet address that supports the given selector
    /// @param functionSelector The function selector
    /// @return facetAddress_ The facet address (address(0) if not found)
    function facetAddress(bytes4 functionSelector)
        external view returns (address facetAddress_);
}

/**
 * @title IERC165
 * @dev Interface for ERC-165 Standard Interface Detection
 */
interface IERC165 {
    /// @notice Query if a contract implements an interface
    /// @param interfaceId The interface identifier
    /// @return True if the contract implements `interfaceId`
    function supportsInterface(bytes4 interfaceId) external view returns (bool);
}
