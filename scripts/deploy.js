const { ethers } = require("hardhat");

async function main() {
    console.log("Deploying KipuBank V2 to Sepolia...");
    
    // Get the contract factory
    const KipuBankV2 = await ethers.getContractFactory("KipuBankV2");
    
    // Sepolia configuration
    const usdcToken = "0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238"; // USDC on Sepolia
    const ethUsdPriceFeed = "0x694AA1769357215DE4FAC081bf1f309aDC325306"; // ETH/USD Sepolia
    const maxBankCapUsd = ethers.utils.parseEther("1000000"); // $1M USD cap
    const maxWithdrawalPerTxUsd = ethers.utils.parseEther("10000"); // $10K USD per tx
    const admin = await ethers.getSigners().then(signers => signers[0].address);
    
    console.log("Deployment parameters:");
    console.log("- USDC Token:", usdcToken);
    console.log("- ETH/USD Price Feed:", ethUsdPriceFeed);
    console.log("- Max Bank Cap (USD):", ethers.utils.formatEther(maxBankCapUsd));
    console.log("- Max Withdrawal per TX (USD):", ethers.utils.formatEther(maxWithdrawalPerTxUsd));
    console.log("- Admin:", admin);
    
    // Deploy the contract
    const kipuBank = await KipuBankV2.deploy(
        usdcToken,
        ethUsdPriceFeed,
        maxBankCapUsd,
        maxWithdrawalPerTxUsd,
        admin
    );
    
    await kipuBank.deployed();
    
    console.log("KipuBank V2 deployed to:", kipuBank.address);
    console.log("Transaction hash:", kipuBank.deployTransaction.hash);
    
    // Verify deployment
    console.log("\nVerifying deployment...");
    const bankState = await kipuBank.getBankState();
    console.log("Bank State:", {
        totalDeposits: bankState.totalNumberOfDeposits.toString(),
        totalWithdrawals: bankState.totalNumberOfWithdrawals.toString(),
        currentBalanceUsd: ethers.utils.formatEther(bankState.currentBankBalanceUsd),
        maxBankCapUsd: ethers.utils.formatEther(bankState.maxBankCapUsd),
        maxWithdrawalPerTxUsd: ethers.utils.formatEther(bankState.maxWithdrawalPerTxUsd),
        paused: bankState.paused
    });
    
    // Check if ETH is supported
    const ethSupported = await kipuBank.isTokenSupported("0x0000000000000000000000000000000000000000");
    console.log("ETH supported:", ethSupported);
    
    // Check ETH/USD price
    try {
        const ethPrice = await kipuBank.getEthUsdPrice();
        console.log("Current ETH/USD price:", ethers.utils.formatUnits(ethPrice, 8));
    } catch (error) {
        console.log("Could not fetch ETH price:", error.message);
    }
    
    console.log("\nDeployment completed successfully!");
    console.log("Contract address:", kipuBank.address);
    console.log("Network:", await ethers.provider.getNetwork().then(n => n.name));
    console.log("\nYou can now test with Sepolia ETH!");
}

main()
    .then(() => process.exit(0))
    .catch((error) => {
        console.error(error);
        process.exit(1);
    });
