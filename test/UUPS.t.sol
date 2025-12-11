// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "../src/proxy/ERC1967Proxy.sol";
import {UUPSUpgradeable} from "../src/proxy/UUPSUpgradeable.sol";
import {BoxV1UUPS} from "../src/BoxV1UUPS.sol";
import {BoxV2UUPS} from "../src/BoxV2UUPS.sol";

contract UUPSTest is Test {
    ERC1967Proxy public proxy;
    BoxV1UUPS public boxV1Implementation;
    BoxV2UUPS public boxV2Implementation;

    address public owner = makeAddr("owner");
    address public user = makeAddr("user");

    uint256 constant INITIAL_VALUE = 42;

    function setUp() public {
        vm.startPrank(owner);

        // Deploy implementations
        boxV1Implementation = new BoxV1UUPS();
        boxV2Implementation = new BoxV2UUPS();

        // Prepare initialization data for BoxV1UUPS
        bytes memory initData = abi.encodeWithSelector(
            BoxV1UUPS.initialize.selector,
            INITIAL_VALUE,
            owner
        );

        // Deploy minimal ERC1967 proxy
        proxy = new ERC1967Proxy(address(boxV1Implementation), initData);

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                            DEPLOYMENT TESTS
    //////////////////////////////////////////////////////////////*/

    function test_DeploymentInitializesCorrectly() public view {
        BoxV1UUPS boxProxy = BoxV1UUPS(address(proxy));
        assertEq(boxProxy.retrieve(), INITIAL_VALUE);
        assertEq(boxProxy.version(), "1.0.0");
        assertEq(boxProxy.owner(), owner);
    }

    function test_ImplementationCannotBeInitialized() public {
        // Implementation has _disableInitializers in constructor
        vm.expectRevert();
        boxV1Implementation.initialize(100, user);
    }

    /*//////////////////////////////////////////////////////////////
                            PROXY FUNCTIONALITY TESTS
    //////////////////////////////////////////////////////////////*/

    function test_UserCanInteractWithImplementation() public {
        BoxV1UUPS boxProxy = BoxV1UUPS(address(proxy));

        vm.prank(user);
        boxProxy.store(100);

        assertEq(boxProxy.retrieve(), 100);
    }

    function test_MultipleUsersCanInteract() public {
        BoxV1UUPS boxProxy = BoxV1UUPS(address(proxy));
        address user2 = makeAddr("user2");

        vm.prank(user);
        boxProxy.store(100);
        assertEq(boxProxy.retrieve(), 100);

        vm.prank(user2);
        boxProxy.store(200);
        assertEq(boxProxy.retrieve(), 200);
    }

    /*//////////////////////////////////////////////////////////////
                            UPGRADE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_UpgradeToV2() public {
        BoxV1UUPS boxProxyV1 = BoxV1UUPS(address(proxy));

        // Verify V1 state before upgrade
        assertEq(boxProxyV1.retrieve(), INITIAL_VALUE);
        assertEq(boxProxyV1.version(), "1.0.0");

        // Owner upgrades via the implementation's upgradeToAndCall
        vm.prank(owner);
        boxProxyV1.upgradeToAndCall(address(boxV2Implementation), "");

        // Access as V2
        BoxV2UUPS boxProxyV2 = BoxV2UUPS(address(proxy));

        // Verify state is preserved and version updated
        assertEq(boxProxyV2.retrieve(), INITIAL_VALUE);
        assertEq(boxProxyV2.version(), "2.0.0");
        assertEq(boxProxyV2.owner(), owner);
    }

    function test_UpgradePreservesStorageValues() public {
        BoxV1UUPS boxProxyV1 = BoxV1UUPS(address(proxy));

        // Store a value before upgrade
        vm.prank(user);
        boxProxyV1.store(999);
        assertEq(boxProxyV1.retrieve(), 999);

        // Upgrade to V2
        vm.prank(owner);
        boxProxyV1.upgradeToAndCall(address(boxV2Implementation), "");

        // Verify value is preserved
        BoxV2UUPS boxProxyV2 = BoxV2UUPS(address(proxy));
        assertEq(boxProxyV2.retrieve(), 999);
    }

    function test_V2NewFunctionality() public {
        BoxV1UUPS boxProxyV1 = BoxV1UUPS(address(proxy));

        // Upgrade to V2
        vm.prank(owner);
        boxProxyV1.upgradeToAndCall(address(boxV2Implementation), "");

        BoxV2UUPS boxProxyV2 = BoxV2UUPS(address(proxy));

        // Test new increment function
        uint256 valueBefore = boxProxyV2.retrieve();

        vm.prank(user);
        boxProxyV2.increment();

        assertEq(boxProxyV2.retrieve(), valueBefore + 1);
        assertEq(boxProxyV2.lastUpdatedBy(), user);
    }

    function test_UpgradeWithReinitialization() public {
        BoxV1UUPS boxProxyV1 = BoxV1UUPS(address(proxy));

        // In real scenarios, you might have a reinitialize function for V2
        // Here we just upgrade without re-initialization
        vm.prank(owner);
        boxProxyV1.upgradeToAndCall(address(boxV2Implementation), "");

        BoxV2UUPS boxProxyV2 = BoxV2UUPS(address(proxy));
        assertEq(boxProxyV2.version(), "2.0.0");
    }

    /*//////////////////////////////////////////////////////////////
                            ACCESS CONTROL TESTS
    //////////////////////////////////////////////////////////////*/

    function test_OnlyOwnerCanUpgrade() public {
        BoxV1UUPS boxProxyV1 = BoxV1UUPS(address(proxy));

        vm.prank(user);
        vm.expectRevert(); // OwnableUnauthorizedAccount
        boxProxyV1.upgradeToAndCall(address(boxV2Implementation), "");
    }

    function test_OwnershipTransfer() public {
        BoxV1UUPS boxProxyV1 = BoxV1UUPS(address(proxy));
        address newOwner = makeAddr("newOwner");

        vm.prank(owner);
        boxProxyV1.transferOwnership(newOwner);

        assertEq(boxProxyV1.owner(), newOwner);

        // New owner can upgrade
        vm.prank(newOwner);
        boxProxyV1.upgradeToAndCall(address(boxV2Implementation), "");

        // Old owner cannot upgrade
        BoxV2UUPS boxProxyV2 = BoxV2UUPS(address(proxy));
        BoxV1UUPS newV1 = new BoxV1UUPS();

        vm.prank(owner);
        vm.expectRevert();
        boxProxyV2.upgradeToAndCall(address(newV1), "");
    }

    function test_RenounceOwnershipPreventsUpgrades() public {
        BoxV1UUPS boxProxyV1 = BoxV1UUPS(address(proxy));

        vm.prank(owner);
        boxProxyV1.renounceOwnership();

        assertEq(boxProxyV1.owner(), address(0));

        // Nobody can upgrade now - proxy is effectively immutable
        vm.prank(owner);
        vm.expectRevert();
        boxProxyV1.upgradeToAndCall(address(boxV2Implementation), "");
    }

    /*//////////////////////////////////////////////////////////////
                            UUPS SPECIFIC TESTS
    //////////////////////////////////////////////////////////////*/

    function test_CannotUpgradeToNonUUPS() public {
        BoxV1UUPS boxProxyV1 = BoxV1UUPS(address(proxy));

        // Try to upgrade to a non-UUPS contract (just an EOA address)
        vm.prank(owner);
        vm.expectRevert();
        boxProxyV1.upgradeToAndCall(address(0x1234), "");
    }

    function test_CannotCallUpgradeOnImplementationDirectly() public {
        // Calling upgradeToAndCall directly on implementation (not via proxy)
        // should revert with UUPSUnauthorizedCallContext
        vm.prank(owner);
        vm.expectRevert(UUPSUpgradeable.UUPSUnauthorizedCallContext.selector);
        boxV1Implementation.upgradeToAndCall(address(boxV2Implementation), "");
    }

    function test_ProxiableUUIDReturnsCorrectSlot() public view {
        // proxiableUUID should only be callable on implementation (notDelegated)
        bytes32 slot = boxV1Implementation.proxiableUUID();
        assertEq(slot, 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc);
    }

    function test_ProxiableUUIDRevertsWhenCalledViaProxy() public {
        BoxV1UUPS boxProxy = BoxV1UUPS(address(proxy));

        // Calling proxiableUUID via proxy should revert (notDelegated modifier)
        vm.expectRevert(UUPSUpgradeable.UUPSUnauthorizedCallContext.selector);
        boxProxy.proxiableUUID();
    }

    /*//////////////////////////////////////////////////////////////
                            EVENT TESTS
    //////////////////////////////////////////////////////////////*/

    function test_ValueChangedEventEmitted() public {
        BoxV1UUPS boxProxy = BoxV1UUPS(address(proxy));

        vm.expectEmit(true, true, true, true);
        emit BoxV1UUPS.ValueChanged(100);

        vm.prank(user);
        boxProxy.store(100);
    }

    function test_V2EventIncludesUpdater() public {
        BoxV1UUPS boxProxyV1 = BoxV1UUPS(address(proxy));

        // Upgrade to V2
        vm.prank(owner);
        boxProxyV1.upgradeToAndCall(address(boxV2Implementation), "");

        BoxV2UUPS boxProxyV2 = BoxV2UUPS(address(proxy));

        vm.expectEmit(true, true, true, true);
        emit BoxV2UUPS.ValueChanged(100, user);

        vm.prank(user);
        boxProxyV2.store(100);
    }

    /*//////////////////////////////////////////////////////////////
                            EDGE CASE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_CannotInitializeTwice() public {
        BoxV1UUPS boxProxy = BoxV1UUPS(address(proxy));

        vm.expectRevert(); // InvalidInitialization
        boxProxy.initialize(999, user);
    }

    function test_MultipleUpgrades() public {
        BoxV1UUPS boxProxyV1 = BoxV1UUPS(address(proxy));

        // V1 -> V2
        vm.prank(owner);
        boxProxyV1.upgradeToAndCall(address(boxV2Implementation), "");

        BoxV2UUPS boxProxyV2 = BoxV2UUPS(address(proxy));
        vm.prank(user);
        boxProxyV2.store(500);

        // Deploy a new V1 and downgrade (generally not recommended)
        BoxV1UUPS newV1 = new BoxV1UUPS();

        vm.prank(owner);
        boxProxyV2.upgradeToAndCall(address(newV1), "");

        BoxV1UUPS boxProxyV1Again = BoxV1UUPS(address(proxy));
        assertEq(boxProxyV1Again.retrieve(), 500); // State preserved
        assertEq(boxProxyV1Again.version(), "1.0.0");
    }

    /*//////////////////////////////////////////////////////////////
                            FUZZ TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_StoreAndRetrieve(uint256 value) public {
        BoxV1UUPS boxProxy = BoxV1UUPS(address(proxy));

        vm.prank(user);
        boxProxy.store(value);

        assertEq(boxProxy.retrieve(), value);
    }

    function testFuzz_IncrementAfterUpgrade(uint256 initialValue) public {
        BoxV1UUPS boxProxyV1 = BoxV1UUPS(address(proxy));

        vm.prank(user);
        boxProxyV1.store(initialValue);

        vm.prank(owner);
        boxProxyV1.upgradeToAndCall(address(boxV2Implementation), "");

        BoxV2UUPS boxProxyV2 = BoxV2UUPS(address(proxy));

        // Handle overflow for max uint256
        if (initialValue < type(uint256).max) {
            vm.prank(user);
            boxProxyV2.increment();
            assertEq(boxProxyV2.retrieve(), initialValue + 1);
        }
    }
}

/*//////////////////////////////////////////////////////////////
                        BRICKED PROXY DEMO
//////////////////////////////////////////////////////////////*/

/**
 * @dev Example of a BROKEN implementation that would brick the proxy.
 * DO NOT USE IN PRODUCTION - for educational purposes only!
 */
contract BrokenBoxUUPS {
    uint256 private _value;

    function initialize(uint256 initialValue) public {
        _value = initialValue;
    }

    function store(uint256 newValue) public {
        _value = newValue;
    }

    function retrieve() public view returns (uint256) {
        return _value;
    }

    // NO upgradeToAndCall function!
    // If deployed behind a proxy, it would be stuck forever!
}

contract BrickedProxyTest is Test {
    function test_DemonstrateNonUpgradeableRisk() public {
        // This test demonstrates WHY UUPS implementations must include upgrade logic

        // Deploy a broken implementation (no UUPS functions)
        BrokenBoxUUPS brokenImpl = new BrokenBoxUUPS();

        // Deploy proxy with broken implementation
        bytes memory initData = abi.encodeWithSelector(BrokenBoxUUPS.initialize.selector, 42);
        ERC1967Proxy proxy = new ERC1967Proxy(address(brokenImpl), initData);

        // The proxy works for normal functions
        BrokenBoxUUPS boxProxy = BrokenBoxUUPS(address(proxy));
        assertEq(boxProxy.retrieve(), 42);

        boxProxy.store(100);
        assertEq(boxProxy.retrieve(), 100);

        // BUT there's no way to upgrade!
        // The proxy is now permanently stuck with this implementation.
        // This is the main risk of UUPS pattern.

        // Trying to call any upgrade function would fail because
        // BrokenBoxUUPS doesn't have one.
    }
}
