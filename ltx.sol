// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Snapshot.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract LTX is ERC20, ERC20Snapshot, Ownable {
    uint256 public constant INITIAL_SUPPLY = 50_000_000 * 10**18;

    constructor() ERC20("Lottex Token", "LTX") {
        _mint(msg.sender, INITIAL_SUPPLY);
    }

    function snapshot() external onlyOwner returns (uint256 snapshotId) {
        snapshotId = _snapshot();
    }

    // OZ v4.x → o hook é _beforeTokenTransfer
    function _beforeTokenTransfer(
        address from,
        address to,
        uint256 amount
    ) internal override(ERC20, ERC20Snapshot) {
        super._beforeTokenTransfer(from, to, amount);
    }
}
