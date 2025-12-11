// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {TransparentUpgradeableProxy, ITransparentUpgradeableProxy} from "../src/proxy/TransparentUpgradeableProxy.sol";
import {ProxyAdmin} from "../src/proxy/ProxyAdmin.sol";
import {BoxV1} from "../src/BoxV1.sol";
import {BoxV2} from "../src/BoxV2.sol";

contract TransparentProxyTest is Test {
    TransparentUpgradeableProxy public proxy;
    ProxyAdmin public proxyAdmin;
    BoxV1 public boxV1Implementation;
    BoxV2 public boxV2Implementation;

    address public owner = makeAddr("owner");
    address public user = makeAddr("user");

    uint256 constant INITIAL_VALUE = 42;

    function setUp() public {
        vm.startPrank(owner);

        // Deploy implementations
        boxV1Implementation = new BoxV1();
        boxV2Implementation = new BoxV2();

        // Deploy ProxyAdmin
        proxyAdmin = new ProxyAdmin(owner);

        // Prepare initialization data for BoxV1
        bytes memory initData = abi.encodeWithSelector(BoxV1.initialize.selector, INITIAL_VALUE);

        // Deploy proxy with ProxyAdmin as admin
        proxy = new TransparentUpgradeableProxy(
            address(boxV1Implementation),
            address(proxyAdmin),
            initData
        );

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                            DEPLOYMENT TESTS
    //////////////////////////////////////////////////////////////*/

    function test_DeploymentInitializesCorrectly() public view {
        // Access implementation through proxy as user
        BoxV1 boxProxy = BoxV1(address(proxy));
        assertEq(boxProxy.retrieve(), INITIAL_VALUE);
        assertEq(boxProxy.version(), "1.0.0");
    }

    function test_ProxyAdminOwnership() public view {
        assertEq(proxyAdmin.owner(), owner);
    }

    /*//////////////////////////////////////////////////////////////
                            PROXY FUNCTIONALITY TESTS
    //////////////////////////////////////////////////////////////*/

    function test_UserCanInteractWithImplementation() public {
        BoxV1 boxProxy = BoxV1(address(proxy));

        vm.prank(user);
        boxProxy.store(100);

        assertEq(boxProxy.retrieve(), 100);
    }

    function test_MultipleUsersCanInteract() public {
        BoxV1 boxProxy = BoxV1(address(proxy));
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
        BoxV1 boxProxyV1 = BoxV1(address(proxy));

        // Verify V1 state before upgrade
        assertEq(boxProxyV1.retrieve(), INITIAL_VALUE);
        assertEq(boxProxyV1.version(), "1.0.0");

        // Perform upgrade
        vm.prank(owner);
        proxyAdmin.upgradeAndCall(
            ITransparentUpgradeableProxy(address(proxy)),
            address(boxV2Implementation),
            "" // No initialization data for upgrade
        );

        // Access as V2
        BoxV2 boxProxyV2 = BoxV2(address(proxy));

        // Verify state is preserved after upgrade
        assertEq(boxProxyV2.retrieve(), INITIAL_VALUE);
        assertEq(boxProxyV2.version(), "2.0.0");
    }

    function test_UpgradePreservesStorageValues() public {
        BoxV1 boxProxyV1 = BoxV1(address(proxy));

        // Store a value before upgrade
        vm.prank(user);
        boxProxyV1.store(999);
        assertEq(boxProxyV1.retrieve(), 999);

        // Upgrade to V2
        vm.prank(owner);
        proxyAdmin.upgradeAndCall(
            ITransparentUpgradeableProxy(address(proxy)),
            address(boxV2Implementation),
            ""
        );

        // Verify value is preserved
        BoxV2 boxProxyV2 = BoxV2(address(proxy));
        assertEq(boxProxyV2.retrieve(), 999);
    }

    function test_V2NewFunctionality() public {
        // Upgrade to V2 first
        vm.prank(owner);
        proxyAdmin.upgradeAndCall(
            ITransparentUpgradeableProxy(address(proxy)),
            address(boxV2Implementation),
            ""
        );

        BoxV2 boxProxyV2 = BoxV2(address(proxy));

        // Test new increment function
        uint256 valueBefore = boxProxyV2.retrieve();

        vm.prank(user);
        boxProxyV2.increment();

        assertEq(boxProxyV2.retrieve(), valueBefore + 1);
        assertEq(boxProxyV2.lastUpdatedBy(), user);
    }

    function test_UpgradeWithInitialization() public {
        // Deploy a fresh V2 implementation
        BoxV2 freshV2 = new BoxV2();

        // Prepare reinitialization data (if needed)
        // Note: In practice, you might have a separate reinitialize function
        // Here we just upgrade without calling initialize again

        vm.prank(owner);
        proxyAdmin.upgradeAndCall(
            ITransparentUpgradeableProxy(address(proxy)),
            address(freshV2),
            "" // Could include migration logic here
        );

        BoxV2 boxProxyV2 = BoxV2(address(proxy));
        assertEq(boxProxyV2.version(), "2.0.0");
    }

    /*//////////////////////////////////////////////////////////////
                            ACCESS CONTROL TESTS
    //////////////////////////////////////////////////////////////*/

    function test_OnlyOwnerCanUpgrade() public {
        vm.prank(user);
        vm.expectRevert(); // OwnableUnauthorizedAccount error
        proxyAdmin.upgradeAndCall(
            ITransparentUpgradeableProxy(address(proxy)),
            address(boxV2Implementation),
            ""
        );
    }

    function test_AdminCannotCallImplementationDirectly() public {
        // When admin (ProxyAdmin) calls the proxy directly with a non-upgrade function,
        // it should revert with ProxyDeniedAdminAccess
        vm.prank(address(proxyAdmin));
        vm.expectRevert(TransparentUpgradeableProxy.ProxyDeniedAdminAccess.selector);
        BoxV1(address(proxy)).store(100);
    }

    function test_OwnershipTransfer() public {
        address newOwner = makeAddr("newOwner");

        vm.prank(owner);
        proxyAdmin.transferOwnership(newOwner);

        assertEq(proxyAdmin.owner(), newOwner);

        // New owner can upgrade
        vm.prank(newOwner);
        proxyAdmin.upgradeAndCall(
            ITransparentUpgradeableProxy(address(proxy)),
            address(boxV2Implementation),
            ""
        );

        // Old owner cannot upgrade
        vm.prank(owner);
        vm.expectRevert();
        proxyAdmin.upgradeAndCall(
            ITransparentUpgradeableProxy(address(proxy)),
            address(boxV2Implementation),
            ""
        );
    }

    /*//////////////////////////////////////////////////////////////
                            EVENT TESTS
    //////////////////////////////////////////////////////////////*/

    function test_ValueChangedEventEmitted() public {
        BoxV1 boxProxy = BoxV1(address(proxy));

        vm.expectEmit(true, true, true, true);
        emit BoxV1.ValueChanged(100);

        vm.prank(user);
        boxProxy.store(100);
    }

    function test_V2EventIncludesUpdater() public {
        // Upgrade to V2
        vm.prank(owner);
        proxyAdmin.upgradeAndCall(
            ITransparentUpgradeableProxy(address(proxy)),
            address(boxV2Implementation),
            ""
        );

        BoxV2 boxProxyV2 = BoxV2(address(proxy));

        vm.expectEmit(true, true, true, true);
        emit BoxV2.ValueChanged(100, user);

        vm.prank(user);
        boxProxyV2.store(100);
    }

    /*//////////////////////////////////////////////////////////////
                            EDGE CASE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_CannotInitializeTwice() public {
        BoxV1 boxProxy = BoxV1(address(proxy));

        vm.expectRevert(); // InvalidInitialization error
        boxProxy.initialize(999);
    }

    function test_ImplementationCannotBeUsedDirectly() public {
        // The implementation contract itself should be initialized
        // to prevent it from being taken over
        // Note: In production, you should call _disableInitializers() in constructor
        // For this demo, we show the risk
        boxV1Implementation.initialize(100);
        assertEq(boxV1Implementation.retrieve(), 100);

        // But the proxy state is unaffected
        BoxV1 boxProxy = BoxV1(address(proxy));
        assertEq(boxProxy.retrieve(), INITIAL_VALUE);
    }

    function test_MultipleUpgrades() public {
        // V1 -> V2
        vm.prank(owner);
        proxyAdmin.upgradeAndCall(
            ITransparentUpgradeableProxy(address(proxy)),
            address(boxV2Implementation),
            ""
        );

        BoxV2 boxProxyV2 = BoxV2(address(proxy));
        vm.prank(user);
        boxProxyV2.store(500);

        // V2 -> V1 (downgrade - generally not recommended but possible)
        vm.prank(owner);
        proxyAdmin.upgradeAndCall(
            ITransparentUpgradeableProxy(address(proxy)),
            address(boxV1Implementation),
            ""
        );

        BoxV1 boxProxyV1 = BoxV1(address(proxy));
        assertEq(boxProxyV1.retrieve(), 500); // State preserved
        assertEq(boxProxyV1.version(), "1.0.0");
    }

    /*//////////////////////////////////////////////////////////////
                            FUZZ TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_StoreAndRetrieve(uint256 value) public {
        BoxV1 boxProxy = BoxV1(address(proxy));

        vm.prank(user);
        boxProxy.store(value);

        assertEq(boxProxy.retrieve(), value);
    }

    function testFuzz_IncrementAfterUpgrade(uint256 initialValue) public {
        BoxV1 boxProxyV1 = BoxV1(address(proxy));

        vm.prank(user);
        boxProxyV1.store(initialValue);

        vm.prank(owner);
        proxyAdmin.upgradeAndCall(
            ITransparentUpgradeableProxy(address(proxy)),
            address(boxV2Implementation),
            ""
        );

        BoxV2 boxProxyV2 = BoxV2(address(proxy));

        // Handle overflow for max uint256
        if (initialValue < type(uint256).max) {
            vm.prank(user);
            boxProxyV2.increment();
            assertEq(boxProxyV2.retrieve(), initialValue + 1);
        }
    }
}
