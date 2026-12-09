// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Minimal mock ERC-721 used ONLY in tests to stand in for the
///         real Agent ID contract. AgentCheckIn only calls balanceOf(),
///         so that is all this mock implements faithfully.
contract MockAgentId {
    mapping(address => uint256) private _balances;

    function mint(address to) external {
        _balances[to] += 1;
    }

    function balanceOf(address owner) external view returns (uint256) {
        return _balances[owner];
    }
}
