// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ITransparentUpgradeableProxy} from "./TransparentUpgradeableProxy.sol";

/**
 * @title ProxyAdmin
 * @dev Admin contract for managing TransparentUpgradeableProxy instances.
 *
 * This contract is the recommended way to manage proxy upgrades. It acts as the
 * admin for all your proxies, and you control the ProxyAdmin via ownership.
 *
 * Benefits:
 * - Separates upgrade authority from EOAs
 * - Can manage multiple proxies
 * - Owner can transfer ownership or renounce it
 */
contract ProxyAdmin is Ownable {
    /**
     * @dev The version of this contract
     */
    string public constant UPGRADE_INTERFACE_VERSION = "5.0.0";

    /**
     * @dev Sets the initial owner who can perform upgrades.
     * @param initialOwner The address of the initial owner
     */
    constructor(address initialOwner) Ownable(initialOwner) {}

    /**
     * @dev Upgrades `proxy` to `implementation` and calls a function on the new implementation.
     *
     * Requirements:
     * - This contract must be the admin of `proxy`.
     * - If `data` is not empty, it's used as data for a delegatecall to `implementation`.
     *
     * @param proxy The proxy to upgrade
     * @param implementation The new implementation address
     * @param data Optional calldata to initialize the new implementation
     */
    function upgradeAndCall(
        ITransparentUpgradeableProxy proxy,
        address implementation,
        bytes memory data
    ) public payable virtual onlyOwner {
        proxy.upgradeToAndCall{value: msg.value}(implementation, data);
    }
}
