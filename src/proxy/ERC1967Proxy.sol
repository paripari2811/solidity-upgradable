// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Proxy} from "@openzeppelin/contracts/proxy/Proxy.sol";
import {ERC1967Utils} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Utils.sol";

/**
 * @title ERC1967Proxy
 * @dev A minimal proxy for UUPS pattern.
 *
 * Key difference from Transparent Proxy:
 * - This proxy is very simple - just delegates all calls
 * - Upgrade logic lives in the IMPLEMENTATION, not the proxy
 * - Cheaper to deploy (smaller bytecode)
 * - Risk: If implementation doesn't have upgrade function, proxy is stuck forever
 *
 * The proxy stores the implementation address at the ERC1967 slot:
 * bytes32(uint256(keccak256('eip1967.proxy.implementation')) - 1)
 */
contract ERC1967Proxy is Proxy {
    /**
     * @dev Initializes the proxy with an initial implementation.
     * @param implementation Address of the initial implementation contract
     * @param data Data to send to the implementation via delegatecall (usually initializer)
     */
    constructor(address implementation, bytes memory data) payable {
        ERC1967Utils.upgradeToAndCall(implementation, data);
    }

    /**
     * @dev Returns the current implementation address.
     * @return The address of the current implementation
     */
    function _implementation() internal view virtual override returns (address) {
        return ERC1967Utils.getImplementation();
    }
}
