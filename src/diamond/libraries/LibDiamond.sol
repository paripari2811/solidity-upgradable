// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IDiamond} from "../interfaces/IDiamond.sol";

/**
 * @title LibDiamond
 * @dev Library for Diamond storage and operations.
 *
 * Diamond Pattern Overview (EIP-2535):
 * ┌──────────────────────────────────────────────────────────┐
 * │                      Diamond Proxy                        │
 * │  ┌─────────────────────────────────────────────────────┐ │
 * │  │            Selector → Facet Mapping                 │ │
 * │  │  0x12345678 → FacetA    0xabcdef12 → FacetB        │ │
 * │  │  0x87654321 → FacetA    0x11111111 → FacetC        │ │
 * │  └─────────────────────────────────────────────────────┘ │
 * └──────────────────────────────────────────────────────────┘
 *           │              │              │
 *           ▼              ▼              ▼
 *      ┌────────┐    ┌────────┐    ┌────────┐
 *      │ FacetA │    │ FacetB │    │ FacetC │
 *      │ func1  │    │ func3  │    │ func5  │
 *      │ func2  │    │ func4  │    │ func6  │
 *      └────────┘    └────────┘    └────────┘
 *
 * Benefits:
 * - No 24KB contract size limit (split across facets)
 * - Granular upgrades (upgrade individual functions)
 * - Modular architecture
 * - Single address for multiple contracts' functionality
 */
library LibDiamond {
    /// @dev Storage position for diamond storage (keccak256("diamond.standard.diamond.storage"))
    bytes32 constant DIAMOND_STORAGE_POSITION = 0xc8fcad8db84d3cc18b4c41d551ea0ee66dd599cde068d998e57d5e09332c131c;

    /// @dev Diamond storage structure
    struct DiamondStorage {
        // Maps function selector to facet address and position in facetFunctionSelectors array
        mapping(bytes4 => FacetAddressAndSelectorPosition) facetAddressAndSelectorPosition;
        // Array of facet addresses
        address[] facetAddresses;
        // Maps facet address to its function selectors
        mapping(address => bytes4[]) facetFunctionSelectors;
        // Maps interface ID to whether it's supported
        mapping(bytes4 => bool) supportedInterfaces;
        // Owner of the diamond
        address contractOwner;
    }

    struct FacetAddressAndSelectorPosition {
        address facetAddress;
        uint96 selectorPosition; // Position in facetFunctionSelectors[facetAddress] array
    }

    // Errors
    error NotContractOwner(address sender, address owner);
    error NoSelectorsProvidedForFacetForCut(address facet);
    error CannotAddSelectorsToZeroAddress(bytes4[] selectors);
    error NoBytecodeAtAddress(address contractAddress, string message);
    error CannotAddFunctionToDiamondThatAlreadyExists(bytes4 selector);
    error CannotReplaceFunctionsFromFacetWithZeroAddress(bytes4[] selectors);
    error CannotReplaceImmutableFunction(bytes4 selector);
    error CannotReplaceFunctionWithTheSameFunctionFromTheSameFacet(bytes4 selector);
    error CannotReplaceFunctionThatDoesNotExists(bytes4 selector);
    error RemoveFacetAddressMustBeZeroAddress(address facet);
    error CannotRemoveFunctionThatDoesNotExist(bytes4 selector);
    error CannotRemoveImmutableFunction(bytes4 selector);
    error InitializationFunctionReverted(address initAddress, bytes data);

    // Events
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    /**
     * @dev Get diamond storage
     */
    function diamondStorage() internal pure returns (DiamondStorage storage ds) {
        bytes32 position = DIAMOND_STORAGE_POSITION;
        assembly {
            ds.slot := position
        }
    }

    /**
     * @dev Set the contract owner
     */
    function setContractOwner(address newOwner) internal {
        DiamondStorage storage ds = diamondStorage();
        address previousOwner = ds.contractOwner;
        ds.contractOwner = newOwner;
        emit OwnershipTransferred(previousOwner, newOwner);
    }

    /**
     * @dev Get the contract owner
     */
    function contractOwner() internal view returns (address owner_) {
        owner_ = diamondStorage().contractOwner;
    }

    /**
     * @dev Enforce that the caller is the contract owner
     */
    function enforceIsContractOwner() internal view {
        DiamondStorage storage ds = diamondStorage();
        if (msg.sender != ds.contractOwner) {
            revert NotContractOwner(msg.sender, ds.contractOwner);
        }
    }

    /**
     * @dev Execute diamond cut (add/replace/remove facets)
     */
    function diamondCut(
        IDiamond.FacetCut[] memory cut,
        address init,
        bytes memory data
    ) internal {
        for (uint256 i = 0; i < cut.length; i++) {
            bytes4[] memory selectors = cut[i].functionSelectors;
            address facetAddress = cut[i].facetAddress;

            if (selectors.length == 0) {
                revert NoSelectorsProvidedForFacetForCut(facetAddress);
            }

            IDiamond.FacetCutAction action = cut[i].action;

            if (action == IDiamond.FacetCutAction.Add) {
                addFunctions(facetAddress, selectors);
            } else if (action == IDiamond.FacetCutAction.Replace) {
                replaceFunctions(facetAddress, selectors);
            } else if (action == IDiamond.FacetCutAction.Remove) {
                removeFunctions(facetAddress, selectors);
            }
        }

        emit IDiamond.DiamondCut(cut, init, data);
        initializeDiamondCut(init, data);
    }

    /**
     * @dev Add functions to diamond
     */
    function addFunctions(address facetAddress, bytes4[] memory selectors) internal {
        if (facetAddress == address(0)) {
            revert CannotAddSelectorsToZeroAddress(selectors);
        }

        DiamondStorage storage ds = diamondStorage();
        uint96 selectorCount = uint96(ds.facetFunctionSelectors[facetAddress].length);

        // Add facet address if it doesn't exist
        if (selectorCount == 0) {
            enforceHasContractCode(facetAddress, "Add: facet has no code");
            ds.facetAddresses.push(facetAddress);
        }

        for (uint256 i = 0; i < selectors.length; i++) {
            bytes4 selector = selectors[i];
            address currentFacet = ds.facetAddressAndSelectorPosition[selector].facetAddress;

            if (currentFacet != address(0)) {
                revert CannotAddFunctionToDiamondThatAlreadyExists(selector);
            }

            ds.facetAddressAndSelectorPosition[selector] = FacetAddressAndSelectorPosition({
                facetAddress: facetAddress,
                selectorPosition: selectorCount
            });
            ds.facetFunctionSelectors[facetAddress].push(selector);
            selectorCount++;
        }
    }

    /**
     * @dev Replace functions in diamond
     */
    function replaceFunctions(address facetAddress, bytes4[] memory selectors) internal {
        DiamondStorage storage ds = diamondStorage();

        if (facetAddress == address(0)) {
            revert CannotReplaceFunctionsFromFacetWithZeroAddress(selectors);
        }

        enforceHasContractCode(facetAddress, "Replace: facet has no code");

        for (uint256 i = 0; i < selectors.length; i++) {
            bytes4 selector = selectors[i];
            address currentFacet = ds.facetAddressAndSelectorPosition[selector].facetAddress;

            if (currentFacet == address(0)) {
                revert CannotReplaceFunctionThatDoesNotExists(selector);
            }
            if (currentFacet == address(this)) {
                revert CannotReplaceImmutableFunction(selector);
            }
            if (currentFacet == facetAddress) {
                revert CannotReplaceFunctionWithTheSameFunctionFromTheSameFacet(selector);
            }

            // Replace facet address
            ds.facetAddressAndSelectorPosition[selector].facetAddress = facetAddress;

            // Add to new facet's selectors if not already there
            bool found = false;
            bytes4[] storage newFacetSelectors = ds.facetFunctionSelectors[facetAddress];
            for (uint256 j = 0; j < newFacetSelectors.length; j++) {
                if (newFacetSelectors[j] == selector) {
                    found = true;
                    break;
                }
            }
            if (!found) {
                // Add facet if it's new
                if (newFacetSelectors.length == 0) {
                    ds.facetAddresses.push(facetAddress);
                }
                ds.facetAddressAndSelectorPosition[selector].selectorPosition = uint96(newFacetSelectors.length);
                newFacetSelectors.push(selector);
            }
        }
    }

    /**
     * @dev Remove functions from diamond
     */
    function removeFunctions(address facetAddress, bytes4[] memory selectors) internal {
        DiamondStorage storage ds = diamondStorage();

        if (facetAddress != address(0)) {
            revert RemoveFacetAddressMustBeZeroAddress(facetAddress);
        }

        for (uint256 i = 0; i < selectors.length; i++) {
            bytes4 selector = selectors[i];
            FacetAddressAndSelectorPosition memory oldFacetData = ds.facetAddressAndSelectorPosition[selector];
            address oldFacet = oldFacetData.facetAddress;

            if (oldFacet == address(0)) {
                revert CannotRemoveFunctionThatDoesNotExist(selector);
            }
            if (oldFacet == address(this)) {
                revert CannotRemoveImmutableFunction(selector);
            }

            // Remove selector from old facet
            bytes4[] storage oldFacetSelectors = ds.facetFunctionSelectors[oldFacet];
            uint256 lastIndex = oldFacetSelectors.length - 1;
            uint96 selectorPosition = oldFacetData.selectorPosition;

            // Swap with last and pop
            if (selectorPosition != lastIndex) {
                bytes4 lastSelector = oldFacetSelectors[lastIndex];
                oldFacetSelectors[selectorPosition] = lastSelector;
                ds.facetAddressAndSelectorPosition[lastSelector].selectorPosition = selectorPosition;
            }
            oldFacetSelectors.pop();

            // Remove facet if no more selectors
            if (oldFacetSelectors.length == 0) {
                // Find and remove from facetAddresses
                for (uint256 j = 0; j < ds.facetAddresses.length; j++) {
                    if (ds.facetAddresses[j] == oldFacet) {
                        ds.facetAddresses[j] = ds.facetAddresses[ds.facetAddresses.length - 1];
                        ds.facetAddresses.pop();
                        break;
                    }
                }
            }

            // Delete mapping
            delete ds.facetAddressAndSelectorPosition[selector];
        }
    }

    /**
     * @dev Initialize diamond cut
     */
    function initializeDiamondCut(address init, bytes memory data) internal {
        if (init == address(0)) {
            return;
        }

        enforceHasContractCode(init, "Init: address has no code");

        (bool success, bytes memory error) = init.delegatecall(data);
        if (!success) {
            if (error.length > 0) {
                assembly {
                    let dataSize := mload(error)
                    revert(add(32, error), dataSize)
                }
            } else {
                revert InitializationFunctionReverted(init, data);
            }
        }
    }

    /**
     * @dev Enforce that an address has contract code
     */
    function enforceHasContractCode(address contractAddress, string memory errorMessage) internal view {
        if (contractAddress.code.length == 0) {
            revert NoBytecodeAtAddress(contractAddress, errorMessage);
        }
    }
}
