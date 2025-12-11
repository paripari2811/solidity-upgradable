// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {UpgradeableBeacon} from "../src/proxy/UpgradeableBeacon.sol";
import {BeaconProxy, BeaconProxyFactory} from "../src/proxy/BeaconProxy.sol";
import {BoxV1Beacon} from "../src/BoxV1Beacon.sol";
import {BoxV2Beacon} from "../src/BoxV2Beacon.sol";

contract BeaconProxyTest is Test {
    UpgradeableBeacon public beacon;
    BeaconProxy public proxy;
    BoxV1Beacon public boxV1Implementation;
    BoxV2Beacon public boxV2Implementation;

    address public owner = makeAddr("owner");
    address public user = makeAddr("user");

    uint256 constant INITIAL_VALUE = 42;

    function setUp() public {
        vm.startPrank(owner);

        // Deploy implementations
        boxV1Implementation = new BoxV1Beacon();
        boxV2Implementation = new BoxV2Beacon();

        // Deploy beacon pointing to V1
        beacon = new UpgradeableBeacon(address(boxV1Implementation), owner);

        // Prepare initialization data
        bytes memory initData = abi.encodeWithSelector(
            BoxV1Beacon.initialize.selector,
            INITIAL_VALUE,
            owner
        );

        // Deploy proxy pointing to beacon
        proxy = new BeaconProxy(address(beacon), initData);

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                            DEPLOYMENT TESTS
    //////////////////////////////////////////////////////////////*/

    function test_DeploymentInitializesCorrectly() public view {
        BoxV1Beacon boxProxy = BoxV1Beacon(address(proxy));
        assertEq(boxProxy.retrieve(), INITIAL_VALUE);
        assertEq(boxProxy.version(), "1.0.0");
        assertEq(boxProxy.owner(), owner);
    }

    function test_BeaconPointsToV1() public view {
        assertEq(beacon.implementation(), address(boxV1Implementation));
    }

    function test_BeaconOwnership() public view {
        assertEq(beacon.owner(), owner);
    }

    function test_ImplementationCannotBeInitialized() public {
        vm.expectRevert();
        boxV1Implementation.initialize(100, user);
    }

    /*//////////////////////////////////////////////////////////////
                            PROXY FUNCTIONALITY TESTS
    //////////////////////////////////////////////////////////////*/

    function test_UserCanInteractWithImplementation() public {
        BoxV1Beacon boxProxy = BoxV1Beacon(address(proxy));

        vm.prank(user);
        boxProxy.store(100);

        assertEq(boxProxy.retrieve(), 100);
    }

    function test_MultipleUsersCanInteract() public {
        BoxV1Beacon boxProxy = BoxV1Beacon(address(proxy));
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

    function test_UpgradeBeaconToV2() public {
        BoxV1Beacon boxProxyV1 = BoxV1Beacon(address(proxy));

        // Verify V1 state before upgrade
        assertEq(boxProxyV1.retrieve(), INITIAL_VALUE);
        assertEq(boxProxyV1.version(), "1.0.0");

        // Upgrade beacon to V2
        vm.prank(owner);
        beacon.upgradeTo(address(boxV2Implementation));

        // Beacon now points to V2
        assertEq(beacon.implementation(), address(boxV2Implementation));

        // Proxy automatically uses V2 (no proxy upgrade needed!)
        BoxV2Beacon boxProxyV2 = BoxV2Beacon(address(proxy));
        assertEq(boxProxyV2.retrieve(), INITIAL_VALUE);
        assertEq(boxProxyV2.version(), "2.0.0");
    }

    function test_UpgradePreservesStorageValues() public {
        BoxV1Beacon boxProxyV1 = BoxV1Beacon(address(proxy));

        // Store a value before upgrade
        vm.prank(user);
        boxProxyV1.store(999);
        assertEq(boxProxyV1.retrieve(), 999);

        // Upgrade beacon to V2
        vm.prank(owner);
        beacon.upgradeTo(address(boxV2Implementation));

        // Verify value is preserved
        BoxV2Beacon boxProxyV2 = BoxV2Beacon(address(proxy));
        assertEq(boxProxyV2.retrieve(), 999);
    }

    function test_V2NewFunctionality() public {
        // Upgrade beacon to V2
        vm.prank(owner);
        beacon.upgradeTo(address(boxV2Implementation));

        BoxV2Beacon boxProxyV2 = BoxV2Beacon(address(proxy));

        // Test new increment function
        uint256 valueBefore = boxProxyV2.retrieve();

        vm.prank(user);
        boxProxyV2.increment();

        assertEq(boxProxyV2.retrieve(), valueBefore + 1);
        assertEq(boxProxyV2.lastUpdatedBy(), user);
    }

    /*//////////////////////////////////////////////////////////////
                        MULTIPLE PROXIES TESTS
    //////////////////////////////////////////////////////////////*/

    function test_MultipleProxiesShareBeacon() public {
        // Create second proxy
        bytes memory initData = abi.encodeWithSelector(
            BoxV1Beacon.initialize.selector,
            100,
            user
        );
        BeaconProxy proxy2 = new BeaconProxy(address(beacon), initData);

        BoxV1Beacon box1 = BoxV1Beacon(address(proxy));
        BoxV1Beacon box2 = BoxV1Beacon(address(proxy2));

        // Both are V1
        assertEq(box1.version(), "1.0.0");
        assertEq(box2.version(), "1.0.0");

        // Each has its own storage
        assertEq(box1.retrieve(), INITIAL_VALUE);
        assertEq(box2.retrieve(), 100);

        // Upgrade beacon - BOTH proxies upgrade!
        vm.prank(owner);
        beacon.upgradeTo(address(boxV2Implementation));

        BoxV2Beacon box1V2 = BoxV2Beacon(address(proxy));
        BoxV2Beacon box2V2 = BoxV2Beacon(address(proxy2));

        // Both are now V2
        assertEq(box1V2.version(), "2.0.0");
        assertEq(box2V2.version(), "2.0.0");

        // Storage preserved for both
        assertEq(box1V2.retrieve(), INITIAL_VALUE);
        assertEq(box2V2.retrieve(), 100);
    }

    function test_ManyProxiesUpgradeAtOnce() public {
        // Create 10 proxies
        BeaconProxy[] memory proxies = new BeaconProxy[](10);
        for (uint256 i = 0; i < 10; i++) {
            bytes memory initData = abi.encodeWithSelector(
                BoxV1Beacon.initialize.selector,
                i * 100,
                makeAddr(string(abi.encodePacked("user", i)))
            );
            proxies[i] = new BeaconProxy(address(beacon), initData);
        }

        // All are V1
        for (uint256 i = 0; i < 10; i++) {
            assertEq(BoxV1Beacon(address(proxies[i])).version(), "1.0.0");
            assertEq(BoxV1Beacon(address(proxies[i])).retrieve(), i * 100);
        }

        // Single upgrade
        vm.prank(owner);
        beacon.upgradeTo(address(boxV2Implementation));

        // ALL are now V2
        for (uint256 i = 0; i < 10; i++) {
            assertEq(BoxV2Beacon(address(proxies[i])).version(), "2.0.0");
            assertEq(BoxV2Beacon(address(proxies[i])).retrieve(), i * 100);
        }
    }

    /*//////////////////////////////////////////////////////////////
                            ACCESS CONTROL TESTS
    //////////////////////////////////////////////////////////////*/

    function test_OnlyOwnerCanUpgradeBeacon() public {
        vm.prank(user);
        vm.expectRevert();
        beacon.upgradeTo(address(boxV2Implementation));
    }

    function test_BeaconOwnershipTransfer() public {
        address newOwner = makeAddr("newOwner");

        vm.prank(owner);
        beacon.transferOwnership(newOwner);

        assertEq(beacon.owner(), newOwner);

        // New owner can upgrade
        vm.prank(newOwner);
        beacon.upgradeTo(address(boxV2Implementation));
        assertEq(beacon.implementation(), address(boxV2Implementation));

        // Old owner cannot
        BoxV1Beacon newV1 = new BoxV1Beacon();
        vm.prank(owner);
        vm.expectRevert();
        beacon.upgradeTo(address(newV1));
    }

    function test_CannotUpgradeToNonContract() public {
        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                UpgradeableBeacon.BeaconInvalidImplementation.selector,
                address(0x1234)
            )
        );
        beacon.upgradeTo(address(0x1234));
    }

    /*//////////////////////////////////////////////////////////////
                            FACTORY TESTS
    //////////////////////////////////////////////////////////////*/

    function test_FactoryCreatesProxies() public {
        BeaconProxyFactory factory = new BeaconProxyFactory(address(beacon));

        bytes memory initData = abi.encodeWithSelector(
            BoxV1Beacon.initialize.selector,
            777,
            user
        );

        address proxyAddr = factory.createProxy(initData);

        BoxV1Beacon newBox = BoxV1Beacon(proxyAddr);
        assertEq(newBox.retrieve(), 777);
        assertEq(newBox.owner(), user);
        assertEq(newBox.version(), "1.0.0");
    }

    function test_FactoryDeterministicAddresses() public {
        BeaconProxyFactory factory = new BeaconProxyFactory(address(beacon));

        bytes memory initData = abi.encodeWithSelector(
            BoxV1Beacon.initialize.selector,
            888,
            user
        );
        bytes32 salt = keccak256("my-salt");

        // Predict address
        address predicted = factory.computeProxyAddress(initData, salt);

        // Create with same salt
        address actual = factory.createProxyDeterministic(initData, salt);

        assertEq(predicted, actual);
    }

    function test_FactoryProxiesUpgradeWithBeacon() public {
        BeaconProxyFactory factory = new BeaconProxyFactory(address(beacon));

        // Create multiple proxies via factory
        address[] memory proxies = new address[](3);
        for (uint256 i = 0; i < 3; i++) {
            bytes memory initData = abi.encodeWithSelector(
                BoxV1Beacon.initialize.selector,
                i + 1,
                user
            );
            proxies[i] = factory.createProxy(initData);
        }

        // All are V1
        for (uint256 i = 0; i < 3; i++) {
            assertEq(BoxV1Beacon(proxies[i]).version(), "1.0.0");
        }

        // Upgrade beacon
        vm.prank(owner);
        beacon.upgradeTo(address(boxV2Implementation));

        // All factory-created proxies are now V2
        for (uint256 i = 0; i < 3; i++) {
            assertEq(BoxV2Beacon(proxies[i]).version(), "2.0.0");
        }
    }

    /*//////////////////////////////////////////////////////////////
                            EVENT TESTS
    //////////////////////////////////////////////////////////////*/

    function test_BeaconEmitsUpgradedEvent() public {
        vm.expectEmit(true, true, true, true);
        emit UpgradeableBeacon.Upgraded(address(boxV2Implementation));

        vm.prank(owner);
        beacon.upgradeTo(address(boxV2Implementation));
    }

    function test_ValueChangedEventEmitted() public {
        BoxV1Beacon boxProxy = BoxV1Beacon(address(proxy));

        vm.expectEmit(true, true, true, true);
        emit BoxV1Beacon.ValueChanged(100);

        vm.prank(user);
        boxProxy.store(100);
    }

    /*//////////////////////////////////////////////////////////////
                            EDGE CASE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_CannotInitializeTwice() public {
        BoxV1Beacon boxProxy = BoxV1Beacon(address(proxy));

        vm.expectRevert();
        boxProxy.initialize(999, user);
    }

    function test_MultipleUpgrades() public {
        // V1 -> V2
        vm.prank(owner);
        beacon.upgradeTo(address(boxV2Implementation));

        BoxV2Beacon boxProxyV2 = BoxV2Beacon(address(proxy));
        vm.prank(user);
        boxProxyV2.store(500);

        // V2 -> V1 (downgrade)
        BoxV1Beacon newV1 = new BoxV1Beacon();
        vm.prank(owner);
        beacon.upgradeTo(address(newV1));

        BoxV1Beacon boxProxyV1 = BoxV1Beacon(address(proxy));
        assertEq(boxProxyV1.retrieve(), 500);
        assertEq(boxProxyV1.version(), "1.0.0");
    }

    /*//////////////////////////////////////////////////////////////
                            FUZZ TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_StoreAndRetrieve(uint256 value) public {
        BoxV1Beacon boxProxy = BoxV1Beacon(address(proxy));

        vm.prank(user);
        boxProxy.store(value);

        assertEq(boxProxy.retrieve(), value);
    }

    function testFuzz_IncrementAfterUpgrade(uint256 initialValue) public {
        BoxV1Beacon boxProxyV1 = BoxV1Beacon(address(proxy));

        vm.prank(user);
        boxProxyV1.store(initialValue);

        vm.prank(owner);
        beacon.upgradeTo(address(boxV2Implementation));

        BoxV2Beacon boxProxyV2 = BoxV2Beacon(address(proxy));

        if (initialValue < type(uint256).max) {
            vm.prank(user);
            boxProxyV2.increment();
            assertEq(boxProxyV2.retrieve(), initialValue + 1);
        }
    }

    function testFuzz_ManyProxiesPreserveState(uint8 numProxies) public {
        vm.assume(numProxies > 0 && numProxies <= 20);

        BeaconProxy[] memory proxies = new BeaconProxy[](numProxies);
        uint256[] memory values = new uint256[](numProxies);

        // Create proxies with unique values
        for (uint256 i = 0; i < numProxies; i++) {
            values[i] = uint256(keccak256(abi.encodePacked(i, block.timestamp)));
            bytes memory initData = abi.encodeWithSelector(
                BoxV1Beacon.initialize.selector,
                values[i],
                makeAddr(string(abi.encodePacked("user", i)))
            );
            proxies[i] = new BeaconProxy(address(beacon), initData);
        }

        // Upgrade beacon
        vm.prank(owner);
        beacon.upgradeTo(address(boxV2Implementation));

        // Verify all values preserved
        for (uint256 i = 0; i < numProxies; i++) {
            assertEq(BoxV2Beacon(address(proxies[i])).retrieve(), values[i]);
        }
    }
}
