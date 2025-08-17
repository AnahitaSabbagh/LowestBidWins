# LowestBidWins Auction Smart Contract

## Overview

This smart contract implements a decentralized auction where the **lowest bid wins**. The seller sets the auction duration and minimum acceptable bid. Participants submit bids in ETH, and the one who offers the lowest valid bid by the end of the auction wins.

---

## Features

- **Lowest Bid Wins:** The winner is the participant with the lowest bid above the minimum.
- **Auction Duration:** The auction runs for a configurable period.
- **Bid Extension:** If a bid is submitted close to the auction end, the auction is automatically extended.
- **Multiple Attempts:** Each bidder has a limited number of attempts to submit valid bids.
- **Secure Refunds:** Losing bidders can withdraw their previously placed bids safely.
- **Custom Errors:** Uses custom error handling for efficient gas usage and clarity.

---

## Contract Details

### Constructor

- **Parameters:**
  - `_durationSeconds` (uint64): Duration of the auction in seconds.
  - `_minimumBid` (uint96): The minimum bid amount allowed.

- **Behavior:**
  - Reverts if `_durationSeconds` or `_minimumBid` is zero.
  - Sets the seller as the contract deployer.
  - Calculates the auction end time.
  - Stores the minimum bid.

### submitOffer()

- **Allows bidders to submit a bid by sending ETH.**
- **Requirements:**
  - Auction must be running (not ended and before auction end time).
  - Bid amount must be at least the minimum bid.
  - Bid must be lower than the current best offer.
  - Maximum 3 attempts per bidder.
- **Behavior:**
  - Previous winner’s bid is moved to `pendingReturns` for withdrawal.
  - If bidder had a previous bid, it is added to their `pendingReturns`.
  - Updates current winner and best offer.
  - Extends auction if bid is submitted within the extension window.
  - Emits `OfferSubmitted` and `TimeExtended` events.

### finalizeAuction()

- **Anyone can call to finalize the auction after it ends.**
- **Requirements:**
  - Auction time must have elapsed.
  - Auction must not be finalized already.
- **Behavior:**
  - Marks auction as ended.
  - Transfers best offer amount to the seller.
  - Emits `AuctionFinalized` event.

### withdraw()

- **Allows losing bidders to withdraw their refundable bids.**
- **Requirements:**
  - Auction must be finalized.
  - Caller must not be the winner.
  - Caller must have a pending return amount.
- **Behavior:**
  - Transfers pending return to the caller.
  - Resets caller’s pending return.
  - Emits `RefundClaimed` event.

### View Functions

- `getMyOffer()`: Returns the current caller’s bid.
- `getPendingReturn(address bidder)`: Returns refundable amount for the given address.
- `getBestOffer()`: Returns the current lowest bid.
- `getAuctionTimeLeft()`: Returns time remaining in seconds.

### Fallback and Receive

- Rejects any direct ETH transfers; users must call `submitOffer()` to place bids.

---

## Events

- `OfferSubmitted(address indexed bidder, uint96 amount)`
- `TimeExtended(uint64 newEndTime)`
- `AuctionFinalized(address winner, uint96 amount)`
- `RefundClaimed(address indexed bidder, uint96 amount)`

---

### Note on Pending Tests

Some tests in this project are currently marked as **pending**. This means they are still under development or review.  

- These pending tests **do not affect the core functionality** of the auction contract.  
- All main features, including submitting offers, finalizing the auction, and withdrawing funds, have been fully tested and work as expected.  
- Pending tests will be completed in future updates to ensure full test coverage.

## Deployment

1. Compile with Solidity `^0.8.20`.
2. Deploy specifying auction duration and minimum bid.
3. Interact via `submitOffer`, `finalizeAuction`, and `withdraw`.

---

## Security Notes

- Uses OpenZeppelin’s `ReentrancyGuard` to prevent reentrancy attacks on bid submission and withdrawal.
- Custom errors used for gas-efficient revert reasons.
- Limits bidders to a maximum of 3 attempts.
- Auction automatically extends near the end to prevent last-second sniping.

---

## License

This project is licensed under the MIT License.

---

## Contact

For questions or suggestions, please open an issue or contact [Your Name / Email].

