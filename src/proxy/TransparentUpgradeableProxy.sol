// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Proxy} from "@openzeppelin/contracts/proxy/Proxy.sol";
import {ERC1967Utils} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Utils.sol";

/**
 * @title TransparentUpgradeableProxy
 * @dev A transparent proxy that separates admin and user calls.
 *
 * Key concepts:
 * - Admin calls go to the proxy itself (upgrade, changeAdmin)
 * - User calls are delegated to the implementation
 * - Uses ERC1967 storage slots to avoid storage collisions
 *
 * Storage slots (ERC1967):
 * - Implementation: bytes32(uint256(keccak256('eip1967.proxy.implementation')) - 1)
 * - Admin: bytes32(uint256(keccak256('eip1967.proxy.admin')) - 1)
 */
contract TransparentUpgradeableProxy is Proxy {
    /**
     * @dev The proxy admin address
     */
    address private immutable _admin;

    /**
     * @dev Error: caller is not the admin
     */
    error ProxyDeniedAdminAccess();

    /**
     * @dev Initializes the proxy with an initial implementation and admin.
     * @param implementation_ Address of the initial implementation contract
     * @param admin_ Address of the proxy admin
     * @param data_ Data to send to the implementation via delegatecall (usually initializer)
     */
    constructor(address implementation_, address admin_, bytes memory data_) payable {
        _admin = admin_;
        ERC1967Utils.upgradeToAndCall(implementation_, data_);
    }

    /**
     * @dev Returns the admin address.
     */
    function _proxyAdmin() internal view returns (address) {
        return _admin;
    }

    /**
     * @dev If caller is the admin, process the call internally.
     * Otherwise, delegate to the implementation.
     */
    function _fallback() internal virtual override {
        if (msg.sender == _admin) {
            if (msg.sig == ITransparentUpgradeableProxy.upgradeToAndCall.selector) {
                _dispatchUpgradeToAndCall();
            } else {
                // Admin cannot call implementation functions directly
                // This prevents function selector clashing
                revert ProxyDeniedAdminAccess();
            }
        } else {
            super._fallback();
        }
    }

    /**
     * @dev Handles upgradeToAndCall when called by admin
     */
    function _dispatchUpgradeToAndCall() private {
        (address newImplementation, bytes memory data) = abi.decode(msg.data[4:], (address, bytes));
        ERC1967Utils.upgradeToAndCall(newImplementation, data);
    }

    /**
     * @dev Returns the current implementation address.
     */
    function _implementation() internal view virtual override returns (address) {
        return ERC1967Utils.getImplementation();
    }
}

/**
 * @dev Interface for the TransparentUpgradeableProxy upgrade function.
 */
interface ITransparentUpgradeableProxy {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}
