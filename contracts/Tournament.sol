// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "./StrtToken.sol";

/// @title Tournament — Strout Project
/// @notice On-chain fishing tournaments with transparent $STRT prize pools
contract Tournament is Ownable {

    StrtToken public strtToken;

    struct TournamentData {
        string  name;
        uint256 entryFee;       // in $STRT
        uint256 prizePool;      // accumulated entry fees
        uint256 startTime;
        uint256 endTime;
        bool    finalized;
        address winner;
        address[] participants;
    }

    mapping(uint256 => TournamentData) public tournaments;
    mapping(uint256 => mapping(address => bool)) public isParticipant;
    mapping(uint256 => mapping(address => uint256)) public scores; // catchId used as score proxy

    uint256 public tournamentCount;

    event TournamentCreated(uint256 indexed id, string name, uint256 entryFee, uint256 endTime);
    event PlayerJoined(uint256 indexed tournamentId, address indexed player);
    event TournamentFinalized(uint256 indexed tournamentId, address indexed winner, uint256 prize);

    constructor(address _strtToken, address initialOwner) Ownable(initialOwner) {
        strtToken = StrtToken(_strtToken);
    }

    /// @notice Create a new tournament
    function createTournament(
        string calldata name,
        uint256 entryFee,
        uint256 durationSeconds
    ) external onlyOwner returns (uint256 id) {
        id = tournamentCount++;
        TournamentData storage t = tournaments[id];
        t.name      = name;
        t.entryFee  = entryFee;
        t.startTime = block.timestamp;
        t.endTime   = block.timestamp + durationSeconds;

        emit TournamentCreated(id, name, entryFee, t.endTime);
    }

    /// @notice Join a tournament by paying entry fee in $STRT
    function joinTournament(uint256 tournamentId) external {
        TournamentData storage t = tournaments[tournamentId];
        require(block.timestamp < t.endTime, "Tournament ended");
        require(!isParticipant[tournamentId][msg.sender], "Already joined");

        strtToken.transferFrom(msg.sender, address(this), t.entryFee);
        t.prizePool += t.entryFee;
        t.participants.push(msg.sender);
        isParticipant[tournamentId][msg.sender] = true;

        emit PlayerJoined(tournamentId, msg.sender);
    }

    /// @notice Submit a score (catch count) for a participant
    function submitScore(uint256 tournamentId, address player, uint256 score) external onlyOwner {
        require(isParticipant[tournamentId][player], "Not a participant");
        scores[tournamentId][player] = score;
    }

    /// @notice Finalize tournament and send prize to winner
    function finalizeTournament(uint256 tournamentId) external onlyOwner {
        TournamentData storage t = tournaments[tournamentId];
        require(block.timestamp >= t.endTime, "Tournament still active");
        require(!t.finalized, "Already finalized");

        address winner;
        uint256 topScore;

        for (uint256 i = 0; i < t.participants.length; i++) {
            address p = t.participants[i];
            if (scores[tournamentId][p] > topScore) {
                topScore = scores[tournamentId][p];
                winner   = p;
            }
        }

        t.finalized = true;
        t.winner    = winner;

        if (winner != address(0)) {
            strtToken.transfer(winner, t.prizePool);
        }

        emit TournamentFinalized(tournamentId, winner, t.prizePool);
    }

    /// @notice Get participants of a tournament
    function getParticipants(uint256 tournamentId) external view returns (address[] memory) {
        return tournaments[tournamentId].participants;
    }
}
