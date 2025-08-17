// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract LowestBidWins is ReentrancyGuard {
    // ========== Custom Errors ==========
    error NotSellerAuthorized();
    error AuctionClosedAlready();
    error AuctionNotEnded();
    error AuctionStillOngoing();
    error AuctionExpired();
    error NotLowest();
    error BelowMinimum();
    error NothingToWithdraw();
    error WinnerCannotWithdraw();
    error EmptyBidNotAllowed();
    error TransferFailed();
    error UseSubmitOffer();
    error MaxAttemptsReached();
    error ZeroDuration();
    error ZeroMinimumBid();

    // ========== Storage ==========
    address public immutable seller;
    uint64 public auctionEnd;
    uint96 public immutable minimumBid;
    uint32 public constant EXTENSION_WINDOW = 5 minutes;

    mapping(address => uint96) private _offers;
    mapping(address => uint96) private _pendingReturns;

    address public currentWinner;
    uint96 public bestOffer = type(uint96).max;

    bool public ended;

    uint8 public constant MAX_ATTEMPTS = 3;
    mapping(address => uint8) private _attemptCounts;

    // ========== Events ==========
    event OfferSubmitted(address indexed bidder, uint96 amount);
    event TimeExtended(uint64 newEndTime);
    event AuctionFinalized(address winner, uint96 amount);
    event RefundClaimed(address indexed bidder, uint96 amount);

    // ========== Modifiers ==========
    modifier onlySeller() {
        if (msg.sender != seller) revert NotSellerAuthorized();
        _;
    }

    modifier auctionRunning() {
        if (ended) revert AuctionClosedAlready();
        if (block.timestamp >= auctionEnd) revert AuctionExpired();
        _;
    }

    modifier auctionEnded() {
        if (!ended) revert AuctionNotEnded();
        _;
    }

    // ========== Constructor ==========
    constructor(uint64 _durationSeconds, uint96 _minimumBid) {
        if (_durationSeconds == 0) revert ZeroDuration();
        if (_minimumBid == 0) revert ZeroMinimumBid();

        seller = msg.sender;
        auctionEnd = uint64(block.timestamp + _durationSeconds);
        minimumBid = _minimumBid;
    }

    // ========== Submit Offer ==========
    function submitOffer() external payable auctionRunning nonReentrant {
        if (msg.value == 0) revert EmptyBidNotAllowed();
        if (_attemptCounts[msg.sender] >= MAX_ATTEMPTS) revert MaxAttemptsReached();

        if (msg.value < minimumBid) revert BelowMinimum();
        if (msg.value >= bestOffer) revert NotLowest();

        address previousWinner = currentWinner;
        uint96 previousBest = bestOffer;

        // If you're replacing the previous winner
        if (previousWinner != address(0)) {
            _pendingReturns[previousWinner] += previousBest;
            _offers[previousWinner] = 0;
        }

        // Refund any previous bid from this bidder
        uint96 previousOffer = _offers[msg.sender];
        if (previousOffer > 0) {
            _pendingReturns[msg.sender] += previousOffer;
        }

        _offers[msg.sender] = uint96(msg.value);
        currentWinner = msg.sender;
        bestOffer = uint96(msg.value);
        _attemptCounts[msg.sender] += 1;

        // Extend auction if near the end
        if (auctionEnd - block.timestamp <= EXTENSION_WINDOW) {
            auctionEnd = uint64(block.timestamp + EXTENSION_WINDOW);
            emit TimeExtended(auctionEnd);
        }

        emit OfferSubmitted(msg.sender, uint96(msg.value));
    }

    // ========== Finalize Auction ==========
    function finalizeAuction() external {
        if (block.timestamp < auctionEnd) revert AuctionStillOngoing();
        if (ended) revert AuctionClosedAlready();

        ended = true;

        if (currentWinner != address(0)) {
            (bool success, ) = payable(seller).call{value: bestOffer}("");
            if (!success) revert TransferFailed();

            emit AuctionFinalized(currentWinner, bestOffer);
        } else {
            emit AuctionFinalized(address(0), 0);
        }
    }

    // ========== Withdraw Refunds ==========
    function withdraw() external auctionEnded nonReentrant {
        if (msg.sender == currentWinner) revert WinnerCannotWithdraw();

        uint96 amount = _pendingReturns[msg.sender];
        if (amount == 0) revert NothingToWithdraw();

        delete _pendingReturns[msg.sender];

        (bool success, ) = payable(msg.sender).call{value: amount}("");
        if (!success) revert TransferFailed();

        emit RefundClaimed(msg.sender, amount);
    }

    // ========== View Functions ==========
    function getMyOffer() external view returns (uint96) {
        return _offers[msg.sender];
    }

    function getPendingReturn(address bidder) external view returns (uint96) {
        return _pendingReturns[bidder];
    }

    function getBestOffer() external view returns (uint96) {
        return bestOffer;
    }

    function getAuctionTimeLeft() external view returns (uint64) {
        if (block.timestamp >= auctionEnd) return 0;
        return auctionEnd - uint64(block.timestamp);
    }

    // ========== Fallback ==========
    receive() external payable {
        revert UseSubmitOffer();
    }

    fallback() external payable {
        revert UseSubmitOffer();
    }
}