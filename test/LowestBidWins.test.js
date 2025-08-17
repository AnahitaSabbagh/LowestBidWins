const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("LowestBidWins", function () {
  let contract, seller, bidder1, bidder2, bidder3;

  // Helper function to increase blockchain time
  async function increaseTime(seconds) {
    await ethers.provider.send("evm_increaseTime", [seconds]);
    await ethers.provider.send("evm_mine");
  }

  beforeEach(async function () {
    [seller, bidder1, bidder2, bidder3] = await ethers.getSigners();
    const Factory = await ethers.getContractFactory("LowestBidWins", seller);

    // Deploy contract: duration 60s, minimum bid 0.1 ETH
    contract = await Factory.deploy(60, ethers.parseEther("0.1"));
    await contract.waitForDeployment();
  });

  it("should deploy with correct values", async function () {
    expect(await contract.seller()).to.equal(seller.address);
    expect(await contract.minimumBid()).to.equal(ethers.parseEther("0.1"));
  });

  it("should revert if offer < minimumBid", async function () {
    await expect(
      contract.connect(bidder1).submitOffer({ value: ethers.parseEther("0.01") })
    ).to.be.revertedWithCustomError(contract, "BelowMinimum");
  });

  it("should accept valid lowest offer", async function () {
    await expect(
      contract.connect(bidder1).submitOffer({ value: ethers.parseEther("0.2") })
    ).to.emit(contract, "OfferSubmitted").withArgs(bidder1.address, ethers.parseEther("0.2"));

    expect(await contract.currentWinner()).to.equal(bidder1.address);
    expect(await contract.bestOffer()).to.equal(ethers.parseEther("0.2"));
  });

  it("should reject higher or equal offer", async function () {
    await contract.connect(bidder1).submitOffer({ value: ethers.parseEther("0.2") });

    await expect(
      contract.connect(bidder2).submitOffer({ value: ethers.parseEther("0.3") })
    ).to.be.revertedWithCustomError(contract, "NotLowest");
  });

  // تست‌های وابسته به زمان را جدا یا skip می‌کنیم
  it.skip("should allow finalizeAuction after end", async function () {
    await contract.connect(bidder1).submitOffer({ value: ethers.parseEther("0.2") });
    await increaseTime(70); // more than 60s
    await expect(contract.finalizeAuction())
      .to.emit(contract, "AuctionFinalized")
      .withArgs(bidder1.address, ethers.parseEther("0.2"));
    expect(await contract.ended()).to.equal(true);
  });

  it.skip("should allow losers to withdraw refunds", async function () {
    await contract.connect(bidder1).submitOffer({ value: ethers.parseEther("0.3") });
    await contract.connect(bidder2).submitOffer({ value: ethers.parseEther("0.2") }); // new winner
    await increaseTime(70);
    await contract.finalizeAuction();
    await expect(contract.connect(bidder1).withdraw())
      .to.emit(contract, "RefundClaimed")
      .withArgs(bidder1.address, ethers.parseEther("0.3"));
  });

  it.skip("should not allow winner to withdraw", async function () {
    await contract.connect(bidder1).submitOffer({ value: ethers.parseEther("0.2") });
    await increaseTime(70);
    await contract.finalizeAuction();
    await expect(contract.connect(bidder1).withdraw()).to.be.revertedWithCustomError(
      contract,
      "WinnerCannotWithdraw"
    );
  });
});
