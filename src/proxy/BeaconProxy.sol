// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Proxy} from "@openzeppelin/contracts/proxy/Proxy.sol";
import {ERC1967Utils} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Utils.sol";
import {UpgradeableBeacon} from "./UpgradeableBeacon.sol";

/**
 * @title BeaconProxy
 * @dev A proxy that gets its implementation address from a beacon contract.
 *
 * How it works:
 * 1. BeaconProxy stores the beacon address (not implementation)
 * 2. On every call, proxy asks beacon for current implementation
 * 3. Proxy then delegatecalls to that implementation
 *
 * Storage (ERC1967):
 * - Beacon slot: bytes32(uint256(keccak256('eip1967.proxy.beacon')) - 1)
 *
 * Gas consideration:
 * - Each call has extra SLOAD to read beacon address
 * - Then external call to beacon.implementation()
 * - Slightly more expensive per-call than other proxy types
 * - But upgrade is much cheaper when you have many proxies
 */
contract BeaconProxy is Proxy {
    /**
     * @dev Initializes the proxy with a beacon and optional initialization data.
     * @param beacon Address of the beacon contract
     * @param data Optional initialization data to delegatecall to implementation
     */
    constructor(address beacon, bytes memory data) payable {
        ERC1967Utils.upgradeBeaconToAndCall(beacon, data);
    }

    /**
     * @dev Returns the current implementation address from the beacon.
     */
    function _implementation() internal view override returns (address) {
        return UpgradeableBeacon(ERC1967Utils.getBeacon()).implementation();
    }

    /**
     * @dev Returns the beacon address.
     */
    function _getBeacon() internal view returns (address) {
        return ERC1967Utils.getBeacon();
    }
}

/**
 * @title BeaconProxyFactory
 * @dev Factory contract for deploying multiple BeaconProxy instances.
 *
 * This is a common pattern for:
 * - Deploying user-specific contracts (vaults, wallets)
 * - Creating NFT-linked contracts
 * - Any scenario where you need many identical upgradeable contracts
 */
contract BeaconProxyFactory {
    /// @dev The beacon that all created proxies will use
    address public immutable beacon;

    /// @dev Emitted when a new proxy is created
    event ProxyCreated(address indexed proxy, address indexed initializer);

    /**
     * @dev Sets the beacon address for all future proxies.
     * @param beacon_ The beacon contract address
     */
    constructor(address beacon_) {
        beacon = beacon_;
    }

    /**
     * @dev Creates a new BeaconProxy instance.
     * @param data Initialization data to pass to the implementation
     * @return proxy The address of the newly created proxy
     */
    function createProxy(bytes memory data) external returns (address proxy) {
        proxy = address(new BeaconProxy(beacon, data));
        emit ProxyCreated(proxy, msg.sender);
    }

    /**
     * @dev Creates a new BeaconProxy with CREATE2 for deterministic addresses.
     * @param data Initialization data to pass to the implementation
     * @param salt Salt for CREATE2
     * @return proxy The address of the newly created proxy
     */
    function createProxyDeterministic(
        bytes memory data,
        bytes32 salt
    ) external returns (address proxy) {
        proxy = address(new BeaconProxy{salt: salt}(beacon, data));
        emit ProxyCreated(proxy, msg.sender);
    }

    /**
     * @dev Computes the address of a proxy deployed with CREATE2.
     * @param data Initialization data
     * @param salt Salt for CREATE2
     * @return The predicted address
     */
    function computeProxyAddress(
        bytes memory data,
        bytes32 salt
    ) external view returns (address) {
        bytes memory bytecode = abi.encodePacked(
            type(BeaconProxy).creationCode,
            abi.encode(beacon, data)
        );
        bytes32 hash = keccak256(
            abi.encodePacked(bytes1(0xff), address(this), salt, keccak256(bytecode))
        );
        return address(uint160(uint256(hash)));
    }
}
