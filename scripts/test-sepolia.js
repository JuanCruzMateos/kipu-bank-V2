const { ethers } = require("hardhat");

async function main() {
    console.log("Testing KipuBank V2 on Sepolia...");
    
    // Replace with your deployed contract address
    const CONTRACT_ADDRESS = "YOUR_DEPLOYED_CONTRACT_ADDRESS";
    
    // Get the contract instance
    const KipuBankV2 = await ethers.getContractFactory("KipuBankV2");
    const kipuBank = KipuBankV2.attach(CONTRACT_ADDRESS);
    
    const [owner, user1] = await ethers.getSigners();
    
    console.log("Testing with account:", user1.address);
    console.log("Account balance:", ethers.utils.formatEther(await user1.getBalance()), "ETH");
    
    // Test 1: Check contract state
    console.log("\n1. Checking contract state...");
    const bankState = await kipuBank.getBankState();
    console.log("Bank State:", {
        totalDeposits: bankState.totalNumberOfDeposits.toString(),
        totalWithdrawals: bankState.totalNumberOfWithdrawals.toString(),
        currentBalanceUsd: ethers.utils.formatEther(bankState.currentBankBalanceUsd),
        maxBankCapUsd: ethers.utils.formatEther(bankState.maxBankCapUsd),
        maxWithdrawalPerTxUsd: ethers.utils.formatEther(bankState.maxWithdrawalPerTxUsd),
        paused: bankState.paused
    });
    
    // Test 2: Check ETH price
    console.log("\n2. Checking ETH/USD price...");
    try {
        const ethPrice = await kipuBank.getEthUsdPrice();
        console.log("Current ETH/USD price:", ethers.utils.formatUnits(ethPrice, 8));
    } catch (error) {
        console.log("Could not fetch ETH price:", error.message);
    }
    
    // Test 3: Deposit ETH
    console.log("\n3. Testing ETH deposit...");
    const depositAmount = ethers.utils.parseEther("0.01"); // 0.01 ETH
    console.log("Depositing:", ethers.utils.formatEther(depositAmount), "ETH");
    
    try {
        const tx = await kipuBank.connect(user1).depositEth({ value: depositAmount });
        console.log("Deposit transaction hash:", tx.hash);
        await tx.wait();
        console.log("Deposit successful!");
        
        // Check balance
        const balance = await kipuBank.getBalance(user1.address, ethers.constants.AddressZero);
        console.log("User ETH balance:", ethers.utils.formatEther(balance), "ETH");
        
        // Check total balance in USD
        const totalBalanceUsd = await kipuBank.getTotalBalanceUsd(user1.address);
        console.log("User total balance in USD:", ethers.utils.formatEther(totalBalanceUsd), "USD");
        
    } catch (error) {
        console.log("Deposit failed:", error.message);
    }
    
    // Test 4: Withdraw ETH
    console.log("\n4. Testing ETH withdrawal...");
    const withdrawAmount = ethers.utils.parseEther("0.005"); // 0.005 ETH
    console.log("Withdrawing:", ethers.utils.formatEther(withdrawAmount), "ETH");
    
    try {
        const tx = await kipuBank.connect(user1).withdrawEth(withdrawAmount);
        console.log("Withdrawal transaction hash:", tx.hash);
        await tx.wait();
        console.log("Withdrawal successful!");
        
        // Check balance after withdrawal
        const balance = await kipuBank.getBalance(user1.address, ethers.constants.AddressZero);
        console.log("User ETH balance after withdrawal:", ethers.utils.formatEther(balance), "ETH");
        
    } catch (error) {
        console.log("Withdrawal failed:", error.message);
    }
    
    // Test 5: Check final state
    console.log("\n5. Final contract state...");
    const finalBankState = await kipuBank.getBankState();
    console.log("Final Bank State:", {
        totalDeposits: finalBankState.totalNumberOfDeposits.toString(),
        totalWithdrawals: finalBankState.totalNumberOfWithdrawals.toString(),
        currentBalanceUsd: ethers.utils.formatEther(finalBankState.currentBankBalanceUsd),
        paused: finalBankState.paused
    });
    
    console.log("\nTest completed!");
}

main()
    .then(() => process.exit(0))
    .catch((error) => {
        console.error(error);
        process.exit(1);
    });
