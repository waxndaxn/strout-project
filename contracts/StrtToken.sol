// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/// @title $STRT Token — Strout Project
/// @notice ERC-20 token used to reward anglers for verified fish catches
contract StrtToken is ERC20, Ownable {
    uint256 public constant MAX_SUPPLY = 1_000_000_000 * 10 ** 18; // 1 Billion $STRT

    address public catchRewardContract;

    event CatchRewardContractSet(address indexed contractAddress);

    modifier onlyCatchReward() {
        require(msg.sender == catchRewardContract, "Caller is not CatchReward contract");
        _;
    }

    constructor(address initialOwner) ERC20("Strout Token", "STRT") Ownable(initialOwner) {
        // Mint initial supply to owner for liquidity & ecosystem bootstrapping
        _mint(initialOwner, 250_000_000 * 10 ** 18); // 25% initial mint
    }

    /// @notice Set the CatchReward contract address allowed to mint rewards
    function setCatchRewardContract(address _contract) external onlyOwner {
        catchRewardContract = _contract;
        emit CatchRewardContractSet(_contract);
    }

    /// @notice Mint reward tokens — only callable by CatchReward contract
    function mintReward(address angler, uint256 amount) external onlyCatchReward {
        require(totalSupply() + amount <= MAX_SUPPLY, "Exceeds max supply");
        _mint(angler, amount);
    }
}
