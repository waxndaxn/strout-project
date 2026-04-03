// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "./StrtToken.sol";

/// @title CatchReward — Strout Project
/// @notice Handles catch submission, verification, and $STRT reward distribution
contract CatchReward is Ownable {

    StrtToken public strtToken;

    // Reward amounts per rarity tier (in $STRT, 18 decimals)
    uint256 public constant REWARD_COMMON    = 10  * 10 ** 18;
    uint256 public constant REWARD_UNCOMMON  = 25  * 10 ** 18;
    uint256 public constant REWARD_RARE      = 75  * 10 ** 18;
    uint256 public constant REWARD_LEGENDARY = 200 * 10 ** 18;

    enum Rarity { Common, Uncommon, Rare, Legendary }
    enum CatchStatus { Pending, Verified, Rejected }

    struct Catch {
        address angler;
        string  ipfsHash;       // Photo stored on IPFS
        string  species;
        Rarity  rarity;
        int256  latitude;
        int256  longitude;
        uint256 timestamp;
        CatchStatus status;
        uint256 upvotes;
        uint256 downvotes;
        bool    rewarded;
    }

    mapping(uint256 => Catch) public catches;
    mapping(uint256 => mapping(address => bool)) public hasVoted;
    mapping(address => uint256[]) public anglerCatches;

    uint256 public catchCount;
    uint256 public constant VOTES_NEEDED = 5; // Min votes to finalize verification

    event CatchSubmitted(uint256 indexed catchId, address indexed angler, string species);
    event CatchVerified(uint256 indexed catchId, address indexed angler, uint256 reward);
    event CatchRejected(uint256 indexed catchId);
    event VoteCast(uint256 indexed catchId, address indexed voter, bool upvote);

    constructor(address _strtToken, address initialOwner) Ownable(initialOwner) {
        strtToken = StrtToken(_strtToken);
    }

    /// @notice Angler submits a new catch
    function submitCatch(
        string calldata ipfsHash,
        string calldata species,
        Rarity rarity,
        int256 latitude,
        int256 longitude
    ) external returns (uint256 catchId) {
        catchId = catchCount++;

        catches[catchId] = Catch({
            angler:    msg.sender,
            ipfsHash:  ipfsHash,
            species:   species,
            rarity:    rarity,
            latitude:  latitude,
            longitude: longitude,
            timestamp: block.timestamp,
            status:    CatchStatus.Pending,
            upvotes:   0,
            downvotes: 0,
            rewarded:  false
        });

        anglerCatches[msg.sender].push(catchId);
        emit CatchSubmitted(catchId, msg.sender, species);
    }

    /// @notice Community members vote to verify or reject a catch
    function vote(uint256 catchId, bool upvote) external {
        Catch storage c = catches[catchId];
        require(c.status == CatchStatus.Pending, "Catch not pending");
        require(c.angler != msg.sender, "Cannot vote on own catch");
        require(!hasVoted[catchId][msg.sender], "Already voted");

        hasVoted[catchId][msg.sender] = true;

        if (upvote) {
            c.upvotes++;
        } else {
            c.downvotes++;
        }

        emit VoteCast(catchId, msg.sender, upvote);

        // Auto-finalize when enough votes are cast
        uint256 totalVotes = c.upvotes + c.downvotes;
        if (totalVotes >= VOTES_NEEDED) {
            if (c.upvotes > c.downvotes) {
                _verifyCatch(catchId);
            } else {
                c.status = CatchStatus.Rejected;
                emit CatchRejected(catchId);
            }
        }
    }

    /// @notice Owner (or AI oracle) can manually verify a catch
    function adminVerify(uint256 catchId) external onlyOwner {
        _verifyCatch(catchId);
    }

    /// @notice Owner can reject a fraudulent catch
    function adminReject(uint256 catchId) external onlyOwner {
        catches[catchId].status = CatchStatus.Rejected;
        emit CatchRejected(catchId);
    }

    /// @dev Internal: mark catch verified and distribute reward
    function _verifyCatch(uint256 catchId) internal {
        Catch storage c = catches[catchId];
        require(c.status == CatchStatus.Pending, "Already finalized");
        require(!c.rewarded, "Already rewarded");

        c.status  = CatchStatus.Verified;
        c.rewarded = true;

        uint256 reward = _getReward(c.rarity);
        strtToken.mintReward(c.angler, reward);

        emit CatchVerified(catchId, c.angler, reward);
    }

    /// @dev Returns reward amount based on rarity
    function _getReward(Rarity rarity) internal pure returns (uint256) {
        if (rarity == Rarity.Common)    return REWARD_COMMON;
        if (rarity == Rarity.Uncommon)  return REWARD_UNCOMMON;
        if (rarity == Rarity.Rare)      return REWARD_RARE;
        return REWARD_LEGENDARY;
    }

    /// @notice Get all catch IDs for an angler
    function getAnglerCatches(address angler) external view returns (uint256[] memory) {
        return anglerCatches[angler];
    }
}
