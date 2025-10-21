const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("KipuBank V2", function () {
    let kipuBank;
    let owner;
    let user1;
    let user2;
    let mockUsdc;
    let mockPriceFeed;
    
    const INITIAL_BANK_CAP_USD = ethers.utils.parseEther("1000000"); // $1M
    const INITIAL_MAX_WITHDRAWAL_USD = ethers.utils.parseEther("10000"); // $10K
    const ETH_PRICE_USD = 2000; // $2000 per ETH (8 decimals for Chainlink)
    
    beforeEach(async function () {
        [owner, user1, user2] = await ethers.getSigners();
        
        // Deploy mock USDC token
        const MockERC20 = await ethers.getContractFactory("MockERC20");
        mockUsdc = await MockERC20.deploy("USD Coin", "USDC", 6);
        await mockUsdc.deployed();
        
        // Deploy mock price feed
        const MockPriceFeed = await ethers.getContractFactory("MockPriceFeed");
        mockPriceFeed = await MockPriceFeed.deploy(ETH_PRICE_USD * 1e8); // 8 decimals
        await mockPriceFeed.deployed();
        
        // Deploy KipuBank V2
        const KipuBankV2 = await ethers.getContractFactory("KipuBankV2");
        kipuBank = await KipuBankV2.deploy(
            mockUsdc.address,
            mockPriceFeed.address,
            INITIAL_BANK_CAP_USD,
            INITIAL_MAX_WITHDRAWAL_USD,
            owner.address
        );
        await kipuBank.deployed();
        
        // Mint USDC to users for testing
        await mockUsdc.mint(user1.address, ethers.utils.parseUnits("10000", 6));
        await mockUsdc.mint(user2.address, ethers.utils.parseUnits("10000", 6));
    });
    
    describe("Deployment", function () {
        it("Should set the correct initial values", async function () {
            const bankState = await kipuBank.getBankState();
            expect(bankState.maxBankCapUsd).to.equal(INITIAL_BANK_CAP_USD);
            expect(bankState.maxWithdrawalPerTxUsd).to.equal(INITIAL_MAX_WITHDRAWAL_USD);
            expect(bankState.paused).to.be.false;
        });
        
        it("Should set the correct roles", async function () {
            const adminRole = await kipuBank.ADMIN_ROLE();
            const operatorRole = await kipuBank.OPERATOR_ROLE();
            
            expect(await kipuBank.hasRole(adminRole, owner.address)).to.be.true;
            expect(await kipuBank.hasRole(operatorRole, owner.address)).to.be.true;
        });
        
        it("Should support ETH by default", async function () {
            const ethSupported = await kipuBank.isTokenSupported(ethers.constants.AddressZero);
            expect(ethSupported).to.be.true;
        });
    });
    
    describe("ETH Deposits", function () {
        it("Should allow ETH deposits", async function () {
            const depositAmount = ethers.utils.parseEther("1");
            await expect(kipuBank.connect(user1).depositEth({ value: depositAmount }))
                .to.emit(kipuBank, "KipuBank_Deposit")
                .withArgs(user1.address, ethers.constants.AddressZero, depositAmount, depositAmount.mul(ETH_PRICE_USD), depositAmount.mul(ETH_PRICE_USD));
        });
        
        it("Should reject zero ETH deposits", async function () {
            await expect(kipuBank.connect(user1).depositEth({ value: 0 }))
                .to.be.revertedWithCustomError(kipuBank, "KipuBank_NonPositiveAmount");
        });
        
        it("Should reject deposits that exceed bank cap", async function () {
            const largeAmount = INITIAL_BANK_CAP_USD.div(ETH_PRICE_USD).add(1);
            await expect(kipuBank.connect(user1).depositEth({ value: largeAmount }))
                .to.be.revertedWithCustomError(kipuBank, "KipuBank_ExceedsBankCap");
        });
    });
    
    describe("ETH Withdrawals", function () {
        beforeEach(async function () {
            // User1 deposits 2 ETH
            await kipuBank.connect(user1).depositEth({ value: ethers.utils.parseEther("2") });
        });
        
        it("Should allow ETH withdrawals", async function () {
            const withdrawAmount = ethers.utils.parseEther("1");
            await expect(kipuBank.connect(user1).withdrawEth(withdrawAmount))
                .to.emit(kipuBank, "KipuBank_Withdraw");
        });
        
        it("Should reject withdrawals exceeding balance", async function () {
            const withdrawAmount = ethers.utils.parseEther("3");
            await expect(kipuBank.connect(user1).withdrawEth(withdrawAmount))
                .to.be.revertedWithCustomError(kipuBank, "KipuBank_InsufficientBalance");
        });
        
        it("Should reject withdrawals exceeding per-tx limit", async function () {
            const largeAmount = INITIAL_MAX_WITHDRAWAL_USD.div(ETH_PRICE_USD).add(1);
            await expect(kipuBank.connect(user1).withdrawEth(largeAmount))
                .to.be.revertedWithCustomError(kipuBank, "KipuBank_ExceedsWithdrawalLimit");
        });
    });
    
    describe("Token Management", function () {
        it("Should allow admin to add supported tokens", async function () {
            await expect(kipuBank.connect(owner).addSupportedToken(mockUsdc.address, 6))
                .to.emit(kipuBank, "KipuBank_TokenAdded")
                .withArgs(mockUsdc.address, 6);
        });
        
        it("Should reject non-admin from adding tokens", async function () {
            await expect(kipuBank.connect(user1).addSupportedToken(mockUsdc.address, 6))
                .to.be.revertedWithCustomError(kipuBank, "KipuBank_UnauthorizedRole");
        });
        
        it("Should allow admin to remove supported tokens", async function () {
            // First add the token
            await kipuBank.connect(owner).addSupportedToken(mockUsdc.address, 6);
            
            // Then remove it
            await expect(kipuBank.connect(owner).removeSupportedToken(mockUsdc.address))
                .to.emit(kipuBank, "KipuBank_TokenRemoved")
                .withArgs(mockUsdc.address);
        });
    });
    
    describe("Pause Functionality", function () {
        it("Should allow admin to pause the contract", async function () {
            await expect(kipuBank.connect(owner).pause())
                .to.emit(kipuBank, "KipuBank_Paused")
                .withArgs(owner.address);
        });
        
        it("Should prevent deposits when paused", async function () {
            await kipuBank.connect(owner).pause();
            await expect(kipuBank.connect(user1).depositEth({ value: ethers.utils.parseEther("1") }))
                .to.be.revertedWithCustomError(kipuBank, "KipuBank_Paused");
        });
        
        it("Should allow admin to unpause the contract", async function () {
            await kipuBank.connect(owner).pause();
            await expect(kipuBank.connect(owner).unpause())
                .to.emit(kipuBank, "KipuBank_Unpaused")
                .withArgs(owner.address);
        });
    });
    
    describe("Emergency Functions", function () {
        it("Should allow admin to perform emergency withdrawal", async function () {
            // First deposit some ETH
            await kipuBank.connect(user1).depositEth({ value: ethers.utils.parseEther("1") });
            
            const contractBalance = await ethers.provider.getBalance(kipuBank.address);
            await expect(kipuBank.connect(owner).emergencyWithdraw(ethers.constants.AddressZero, contractBalance, owner.address))
                .to.emit(kipuBank, "KipuBank_EmergencyWithdraw");
        });
    });
    
    describe("View Functions", function () {
        beforeEach(async function () {
            // User1 deposits 1 ETH
            await kipuBank.connect(user1).depositEth({ value: ethers.utils.parseEther("1") });
        });
        
        it("Should return correct balance", async function () {
            const balance = await kipuBank.getBalance(user1.address, ethers.constants.AddressZero);
            expect(balance).to.equal(ethers.utils.parseEther("1"));
        });
        
        it("Should return correct total balance in USD", async function () {
            const totalBalanceUsd = await kipuBank.getTotalBalanceUsd(user1.address);
            expect(totalBalanceUsd).to.equal(ethers.utils.parseEther("2000")); // 1 ETH * $2000
        });
        
        it("Should return correct bank state", async function () {
            const bankState = await kipuBank.getBankState();
            expect(bankState.totalNumberOfDeposits).to.equal(1);
            expect(bankState.currentBankBalanceUsd).to.equal(ethers.utils.parseEther("2000"));
        });
    });
});

// Mock contracts are defined in separate Solidity files
