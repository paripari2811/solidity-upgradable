// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {Diamond} from "../src/diamond/Diamond.sol";
import {IDiamond, IDiamondCut, IDiamondLoupe, IERC165} from "../src/diamond/interfaces/IDiamond.sol";
import {DiamondCutFacet} from "../src/diamond/facets/DiamondCutFacet.sol";
import {DiamondLoupeFacet} from "../src/diamond/facets/DiamondLoupeFacet.sol";
import {OwnershipFacet} from "../src/diamond/facets/OwnershipFacet.sol";
import {BoxFacetV1} from "../src/diamond/facets/BoxFacetV1.sol";
import {BoxFacetV2} from "../src/diamond/facets/BoxFacetV2.sol";
import {LibDiamond} from "../src/diamond/libraries/LibDiamond.sol";

contract DiamondTest is Test {
    Diamond public diamond;
    DiamondCutFacet public diamondCutFacet;
    DiamondLoupeFacet public diamondLoupeFacet;
    OwnershipFacet public ownershipFacet;
    BoxFacetV1 public boxFacetV1;
    BoxFacetV2 public boxFacetV2;

    address public owner = makeAddr("owner");
    address public user = makeAddr("user");

    uint256 constant INITIAL_VALUE = 42;

    // Interfaces for interacting with diamond
    IDiamondCut internal diamondCut;
    IDiamondLoupe internal diamondLoupe;
    OwnershipFacet internal ownership;
    BoxFacetV1 internal boxV1;
    BoxFacetV2 internal boxV2;

    function setUp() public {
        vm.startPrank(owner);

        // Deploy facets
        diamondCutFacet = new DiamondCutFacet();
        diamondLoupeFacet = new DiamondLoupeFacet();
        ownershipFacet = new OwnershipFacet();
        boxFacetV1 = new BoxFacetV1();
        boxFacetV2 = new BoxFacetV2();

        // Prepare initial facet cuts
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](4);

        // DiamondCutFacet
        bytes4[] memory cutSelectors = new bytes4[](1);
        cutSelectors[0] = DiamondCutFacet.diamondCut.selector;
        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(diamondCutFacet),
            action: IDiamond.FacetCutAction.Add,
            functionSelectors: cutSelectors
        });

        // DiamondLoupeFacet
        bytes4[] memory loupeSelectors = new bytes4[](5);
        loupeSelectors[0] = DiamondLoupeFacet.facets.selector;
        loupeSelectors[1] = DiamondLoupeFacet.facetFunctionSelectors.selector;
        loupeSelectors[2] = DiamondLoupeFacet.facetAddresses.selector;
        loupeSelectors[3] = DiamondLoupeFacet.facetAddress.selector;
        loupeSelectors[4] = DiamondLoupeFacet.supportsInterface.selector;
        cuts[1] = IDiamond.FacetCut({
            facetAddress: address(diamondLoupeFacet),
            action: IDiamond.FacetCutAction.Add,
            functionSelectors: loupeSelectors
        });

        // OwnershipFacet
        bytes4[] memory ownerSelectors = new bytes4[](2);
        ownerSelectors[0] = OwnershipFacet.transferOwnership.selector;
        ownerSelectors[1] = OwnershipFacet.owner.selector;
        cuts[2] = IDiamond.FacetCut({
            facetAddress: address(ownershipFacet),
            action: IDiamond.FacetCutAction.Add,
            functionSelectors: ownerSelectors
        });

        // BoxFacetV1
        bytes4[] memory boxV1Selectors = new bytes4[](4);
        boxV1Selectors[0] = BoxFacetV1.initializeBox.selector;
        boxV1Selectors[1] = BoxFacetV1.store.selector;
        boxV1Selectors[2] = BoxFacetV1.retrieve.selector;
        boxV1Selectors[3] = BoxFacetV1.boxVersion.selector;
        cuts[3] = IDiamond.FacetCut({
            facetAddress: address(boxFacetV1),
            action: IDiamond.FacetCutAction.Add,
            functionSelectors: boxV1Selectors
        });

        // Deploy diamond with initial cuts
        diamond = new Diamond(owner, cuts);

        // Set up interfaces to diamond
        diamondCut = IDiamondCut(address(diamond));
        diamondLoupe = IDiamondLoupe(address(diamond));
        ownership = OwnershipFacet(address(diamond));
        boxV1 = BoxFacetV1(address(diamond));
        boxV2 = BoxFacetV2(address(diamond));

        // Initialize box
        boxV1.initializeBox(INITIAL_VALUE);

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                            DEPLOYMENT TESTS
    //////////////////////////////////////////////////////////////*/

    function test_DeploymentInitializesCorrectly() public view {
        assertEq(boxV1.retrieve(), INITIAL_VALUE);
        assertEq(boxV1.boxVersion(), "1.0.0");
        assertEq(ownership.owner(), owner);
    }

    function test_DiamondHasCorrectFacets() public view {
        address[] memory facetAddresses = diamondLoupe.facetAddresses();
        assertEq(facetAddresses.length, 4); // Cut, Loupe, Ownership, BoxV1
    }

    function test_SupportsInterfaces() public view {
        IERC165 erc165 = IERC165(address(diamond));
        assertTrue(erc165.supportsInterface(type(IERC165).interfaceId));
        assertTrue(erc165.supportsInterface(type(IDiamondCut).interfaceId));
        assertTrue(erc165.supportsInterface(type(IDiamondLoupe).interfaceId));
    }

    /*//////////////////////////////////////////////////////////////
                            LOUPE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_FacetsReturnsAllFacets() public view {
        IDiamondLoupe.Facet[] memory allFacets = diamondLoupe.facets();
        assertEq(allFacets.length, 4);
    }

    function test_FacetFunctionSelectorsReturnsCorrectSelectors() public view {
        bytes4[] memory selectors = diamondLoupe.facetFunctionSelectors(address(boxFacetV1));
        assertEq(selectors.length, 4);
    }

    function test_FacetAddressReturnsCorrectFacet() public view {
        address facet = diamondLoupe.facetAddress(BoxFacetV1.store.selector);
        assertEq(facet, address(boxFacetV1));
    }

    function test_FacetAddressReturnsZeroForUnknownSelector() public view {
        address facet = diamondLoupe.facetAddress(bytes4(0xdeadbeef));
        assertEq(facet, address(0));
    }

    /*//////////////////////////////////////////////////////////////
                            BOX FUNCTIONALITY TESTS
    //////////////////////////////////////////////////////////////*/

    function test_UserCanStoreValue() public {
        vm.prank(user);
        boxV1.store(100);
        assertEq(boxV1.retrieve(), 100);
    }

    function test_MultipleUsersCanInteract() public {
        address user2 = makeAddr("user2");

        vm.prank(user);
        boxV1.store(100);
        assertEq(boxV1.retrieve(), 100);

        vm.prank(user2);
        boxV1.store(200);
        assertEq(boxV1.retrieve(), 200);
    }

    /*//////////////////////////////////////////////////////////////
                            UPGRADE TESTS - REPLACE
    //////////////////////////////////////////////////////////////*/

    function test_ReplaceBoxFunctionsWithV2() public {
        // Verify V1
        assertEq(boxV1.boxVersion(), "1.0.0");

        // Prepare replacement cut
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](1);
        bytes4[] memory replaceSelectors = new bytes4[](4);
        replaceSelectors[0] = BoxFacetV1.initializeBox.selector;
        replaceSelectors[1] = BoxFacetV1.store.selector;
        replaceSelectors[2] = BoxFacetV1.retrieve.selector;
        replaceSelectors[3] = BoxFacetV1.boxVersion.selector;

        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(boxFacetV2),
            action: IDiamond.FacetCutAction.Replace,
            functionSelectors: replaceSelectors
        });

        // Execute diamond cut
        vm.prank(owner);
        diamondCut.diamondCut(cuts, address(0), "");

        // Verify V2
        assertEq(boxV2.boxVersion(), "2.0.0");
        assertEq(boxV2.retrieve(), INITIAL_VALUE); // State preserved
    }

    function test_ReplacePreservesStorage() public {
        // Store value with V1
        vm.prank(user);
        boxV1.store(999);
        assertEq(boxV1.retrieve(), 999);

        // Replace with V2
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](1);
        bytes4[] memory selectors = new bytes4[](4);
        selectors[0] = BoxFacetV1.initializeBox.selector;
        selectors[1] = BoxFacetV1.store.selector;
        selectors[2] = BoxFacetV1.retrieve.selector;
        selectors[3] = BoxFacetV1.boxVersion.selector;

        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(boxFacetV2),
            action: IDiamond.FacetCutAction.Replace,
            functionSelectors: selectors
        });

        vm.prank(owner);
        diamondCut.diamondCut(cuts, address(0), "");

        // Value preserved
        assertEq(boxV2.retrieve(), 999);
    }

    /*//////////////////////////////////////////////////////////////
                            UPGRADE TESTS - ADD
    //////////////////////////////////////////////////////////////*/

    function test_AddNewFunctionsFromV2() public {
        // Add V2's new functions (increment, lastUpdatedBy)
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](1);
        bytes4[] memory newSelectors = new bytes4[](2);
        newSelectors[0] = BoxFacetV2.increment.selector;
        newSelectors[1] = BoxFacetV2.lastUpdatedBy.selector;

        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(boxFacetV2),
            action: IDiamond.FacetCutAction.Add,
            functionSelectors: newSelectors
        });

        vm.prank(owner);
        diamondCut.diamondCut(cuts, address(0), "");

        // Now we can use increment
        uint256 valueBefore = boxV1.retrieve();

        vm.prank(user);
        boxV2.increment();

        assertEq(boxV1.retrieve(), valueBefore + 1);
        assertEq(boxV2.lastUpdatedBy(), user);
    }

    /*//////////////////////////////////////////////////////////////
                            UPGRADE TESTS - REMOVE
    //////////////////////////////////////////////////////////////*/

    function test_RemoveFunctions() public {
        // Remove boxVersion function
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](1);
        bytes4[] memory removeSelectors = new bytes4[](1);
        removeSelectors[0] = BoxFacetV1.boxVersion.selector;

        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(0), // Must be zero for remove
            action: IDiamond.FacetCutAction.Remove,
            functionSelectors: removeSelectors
        });

        vm.prank(owner);
        diamondCut.diamondCut(cuts, address(0), "");

        // boxVersion should now revert (function not found)
        vm.expectRevert(abi.encodeWithSelector(Diamond.FunctionNotFound.selector, BoxFacetV1.boxVersion.selector));
        boxV1.boxVersion();

        // Other functions still work
        assertEq(boxV1.retrieve(), INITIAL_VALUE);
    }

    /*//////////////////////////////////////////////////////////////
                            ACCESS CONTROL TESTS
    //////////////////////////////////////////////////////////////*/

    function test_OnlyOwnerCanDiamondCut() public {
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](1);
        bytes4[] memory selectors = new bytes4[](1);
        selectors[0] = BoxFacetV2.increment.selector;

        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(boxFacetV2),
            action: IDiamond.FacetCutAction.Add,
            functionSelectors: selectors
        });

        vm.prank(user);
        vm.expectRevert(
            abi.encodeWithSelector(LibDiamond.NotContractOwner.selector, user, owner)
        );
        diamondCut.diamondCut(cuts, address(0), "");
    }

    function test_OwnershipTransfer() public {
        address newOwner = makeAddr("newOwner");

        vm.prank(owner);
        ownership.transferOwnership(newOwner);

        assertEq(ownership.owner(), newOwner);

        // New owner can make cuts
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](1);
        bytes4[] memory selectors = new bytes4[](1);
        selectors[0] = BoxFacetV2.increment.selector;

        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(boxFacetV2),
            action: IDiamond.FacetCutAction.Add,
            functionSelectors: selectors
        });

        vm.prank(newOwner);
        diamondCut.diamondCut(cuts, address(0), "");

        // Old owner cannot
        bytes4[] memory selectors2 = new bytes4[](1);
        selectors2[0] = BoxFacetV2.lastUpdatedBy.selector;
        cuts[0].functionSelectors = selectors2;

        vm.prank(owner);
        vm.expectRevert();
        diamondCut.diamondCut(cuts, address(0), "");
    }

    /*//////////////////////////////////////////////////////////////
                            ERROR TESTS
    //////////////////////////////////////////////////////////////*/

    function test_CannotAddExistingFunction() public {
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](1);
        bytes4[] memory selectors = new bytes4[](1);
        selectors[0] = BoxFacetV1.store.selector; // Already exists

        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(boxFacetV2),
            action: IDiamond.FacetCutAction.Add,
            functionSelectors: selectors
        });

        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                LibDiamond.CannotAddFunctionToDiamondThatAlreadyExists.selector,
                BoxFacetV1.store.selector
            )
        );
        diamondCut.diamondCut(cuts, address(0), "");
    }

    function test_CannotReplaceNonExistentFunction() public {
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](1);
        bytes4[] memory selectors = new bytes4[](1);
        selectors[0] = bytes4(0xdeadbeef); // Doesn't exist

        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(boxFacetV2),
            action: IDiamond.FacetCutAction.Replace,
            functionSelectors: selectors
        });

        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                LibDiamond.CannotReplaceFunctionThatDoesNotExists.selector,
                bytes4(0xdeadbeef)
            )
        );
        diamondCut.diamondCut(cuts, address(0), "");
    }

    function test_CannotRemoveNonExistentFunction() public {
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](1);
        bytes4[] memory selectors = new bytes4[](1);
        selectors[0] = bytes4(0xdeadbeef);

        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(0),
            action: IDiamond.FacetCutAction.Remove,
            functionSelectors: selectors
        });

        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                LibDiamond.CannotRemoveFunctionThatDoesNotExist.selector,
                bytes4(0xdeadbeef)
            )
        );
        diamondCut.diamondCut(cuts, address(0), "");
    }

    function test_CannotInitializeBoxTwice() public {
        vm.expectRevert(BoxFacetV1.BoxAlreadyInitialized.selector);
        boxV1.initializeBox(100);
    }

    function test_UnknownFunctionReverts() public {
        // Call a non-existent function using low-level call
        (bool success, bytes memory returnData) = address(diamond).call(abi.encodeWithSelector(bytes4(0x12345678)));

        // Verify call failed
        assertFalse(success);

        // Verify correct error was returned
        bytes memory expectedError = abi.encodeWithSelector(Diamond.FunctionNotFound.selector, bytes4(0x12345678));
        assertEq(returnData, expectedError);
    }

    /*//////////////////////////////////////////////////////////////
                            COMPLEX UPGRADE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_FullUpgradeScenario() public {
        // 1. Start with V1
        assertEq(boxV1.boxVersion(), "1.0.0");
        assertEq(boxV1.retrieve(), INITIAL_VALUE);

        // 2. User stores a value
        vm.prank(user);
        boxV1.store(500);

        // 3. Replace existing + add new functions in one cut
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](2);

        // Replace existing functions
        bytes4[] memory replaceSelectors = new bytes4[](4);
        replaceSelectors[0] = BoxFacetV1.initializeBox.selector;
        replaceSelectors[1] = BoxFacetV1.store.selector;
        replaceSelectors[2] = BoxFacetV1.retrieve.selector;
        replaceSelectors[3] = BoxFacetV1.boxVersion.selector;

        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(boxFacetV2),
            action: IDiamond.FacetCutAction.Replace,
            functionSelectors: replaceSelectors
        });

        // Add new functions
        bytes4[] memory addSelectors = new bytes4[](2);
        addSelectors[0] = BoxFacetV2.increment.selector;
        addSelectors[1] = BoxFacetV2.lastUpdatedBy.selector;

        cuts[1] = IDiamond.FacetCut({
            facetAddress: address(boxFacetV2),
            action: IDiamond.FacetCutAction.Add,
            functionSelectors: addSelectors
        });

        vm.prank(owner);
        diamondCut.diamondCut(cuts, address(0), "");

        // 4. Verify upgrade
        assertEq(boxV2.boxVersion(), "2.0.0");
        assertEq(boxV2.retrieve(), 500); // State preserved

        // 5. Use new functionality
        vm.prank(user);
        boxV2.increment();
        assertEq(boxV2.retrieve(), 501);
        assertEq(boxV2.lastUpdatedBy(), user);
    }

    /*//////////////////////////////////////////////////////////////
                            FUZZ TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_StoreAndRetrieve(uint256 value) public {
        vm.prank(user);
        boxV1.store(value);
        assertEq(boxV1.retrieve(), value);
    }

    function testFuzz_IncrementAfterUpgrade(uint256 initialValue) public {
        vm.prank(user);
        boxV1.store(initialValue);

        // Add increment function
        IDiamond.FacetCut[] memory cuts = new IDiamond.FacetCut[](1);
        bytes4[] memory selectors = new bytes4[](2);
        selectors[0] = BoxFacetV2.increment.selector;
        selectors[1] = BoxFacetV2.lastUpdatedBy.selector;

        cuts[0] = IDiamond.FacetCut({
            facetAddress: address(boxFacetV2),
            action: IDiamond.FacetCutAction.Add,
            functionSelectors: selectors
        });

        vm.prank(owner);
        diamondCut.diamondCut(cuts, address(0), "");

        if (initialValue < type(uint256).max) {
            vm.prank(user);
            boxV2.increment();
            assertEq(boxV1.retrieve(), initialValue + 1);
        }
    }
}
