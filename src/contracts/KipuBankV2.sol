// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/interfaces/AggregatorV3Interface.sol";

/// @title KipuBank V2 - Advanced Multi-Token Banking Contract
/// @notice This contract is for educational purposes. DO NOT USE IN PRODUCTION.
/// @author juancruzmateos
contract KipuBankV2 is AccessControl, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ============ CONSTANTS ============
    
    /// @notice Role identifier for bank administrators
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    
    /// @notice Role identifier for bank operators
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    
    /// @notice Address representing native ETH in token accounting
    address public constant NATIVE_TOKEN = address(0);
    
    /// @notice USDC token address for internal accounting (6 decimals)
    address public immutable i_usdcToken;
    
    /// @notice Chainlink ETH/USD price feed address
    AggregatorV3Interface public immutable i_ethUsdPriceFeed;
    
    /// @notice Maximum bank cap in USD (18 decimals)
    uint256 public immutable i_maxBankCapUsd;
    
    /// @notice Maximum withdrawal per transaction in USD (18 decimals)
    uint256 public immutable i_maxWithdrawalPerTxUsd;

    // ============ STATE VARIABLES ============
    
    /// @notice Total number of deposit operations performed
    uint128 private s_totalNumberOfDeposits;
    
    /// @notice Total number of withdrawal operations performed
    uint128 private s_totalNumberOfWithdrawals;
    
    /// @notice Current total bank balance in USD (18 decimals)
    uint256 private s_currentBankBalanceUsd;
    
    /// @notice Mapping of client address => token address => balance in token's native decimals
    mapping(address => mapping(address => uint256)) private s_balances;
    
    /// @notice Mapping of token address => token decimals
    mapping(address => uint8) private s_tokenDecimals;
    
    /// @notice Mapping of token address => whether token is supported
    mapping(address => bool) private s_supportedTokens;
    
    /// @notice Emergency pause state
    bool private s_paused;

    // ============ EVENTS ============
    
    /// @notice Emitted when a deposit is successful
    /// @param client Address of the client making the deposit
    /// @param token Address of the token being deposited (address(0) for ETH)
    /// @param amount Amount deposited in token's native decimals
    /// @param usdValue USD value of the deposit (18 decimals)
    /// @param totalBalanceUsd Total client balance in USD after deposit
    event KipuBank_Deposit(
        address indexed client,
        address indexed token,
        uint256 amount,
        uint256 usdValue,
        uint256 totalBalanceUsd
    );
    
    /// @notice Emitted when a withdrawal is successful
    /// @param client Address of the client making the withdrawal
    /// @param token Address of the token being withdrawn (address(0) for ETH)
    /// @param amount Amount withdrawn in token's native decimals
    /// @param usdValue USD value of the withdrawal (18 decimals)
    /// @param totalBalanceUsd Total client balance in USD after withdrawal
    event KipuBank_Withdraw(
        address indexed client,
        address indexed token,
        uint256 amount,
        uint256 usdValue,
        uint256 totalBalanceUsd
    );
    
    /// @notice Emitted when a new token is added to supported tokens
    /// @param token Address of the token
    /// @param decimals Number of decimals for the token
    event KipuBank_TokenAdded(address indexed token, uint8 decimals);
    
    /// @notice Emitted when a token is removed from supported tokens
    /// @param token Address of the token
    event KipuBank_TokenRemoved(address indexed token);
    
    /// @notice Emitted when the contract is paused
    event KipuBank_Paused(address account);
    
    /// @notice Emitted when the contract is unpaused
    event KipuBank_Unpaused(address account);
    
    /// @notice Emitted when emergency withdrawal is performed
    /// @param token Address of the token
    /// @param amount Amount withdrawn
    /// @param to Address where tokens were sent
    event KipuBank_EmergencyWithdraw(address indexed token, uint256 amount, address to);

    // ============ ERRORS ============
    
    /// @notice Thrown when a deposit would exceed the global bank cap
    error KipuBank_ExceedsBankCap(uint256 requestedUsd, uint256 availableUsd);
    
    /// @notice Thrown when a client requests more than their vault balance
    error KipuBank_InsufficientBalance(uint256 requested, uint256 available);
    
    /// @notice Thrown when a provided amount is zero (non-positive)
    error KipuBank_NonPositiveAmount();
    
    /// @notice Thrown when a withdrawal request exceeds per-tx limit
    error KipuBank_ExceedsWithdrawalLimit(uint256 requestedUsd, uint256 maxAllowedUsd);
    
    /// @notice Thrown when native transfer fails
    error KipuBank_TransferFailed();
    
    /// @notice Thrown when token is not supported
    error KipuBank_TokenNotSupported(address token);
    
    /// @notice Thrown when price feed data is stale or invalid
    error KipuBank_InvalidPriceFeed();
    
    /// @notice Thrown when contract is paused
    error KipuBank_ContractPaused();
    
    /// @notice Thrown when caller lacks required role
    error KipuBank_UnauthorizedRole(bytes32 role);
    
    /// @notice Thrown when decimal conversion overflows
    error KipuBank_DecimalOverflow();

    // ============ MODIFIERS ============
    
    /// @notice Reverts if amount is zero
    modifier onlyPositiveAmount(uint256 amount) {
        if (amount == 0) revert KipuBank_NonPositiveAmount();
        _;
    }
    
    /// @notice Reverts if contract is paused
    modifier whenNotPaused() {
        if (s_paused) revert KipuBank_ContractPaused();
        _;
    }
    
    /// @notice Reverts if token is not supported
    modifier onlySupportedToken(address token) {
        if (!s_supportedTokens[token]) revert KipuBank_TokenNotSupported(token);
        _;
    }

    // ============ CONSTRUCTOR ============
    
    /// @notice Constructor sets immutable bank parameters and initializes access control
    /// @param _usdcToken Address of USDC token for internal accounting
    /// @param _ethUsdPriceFeed Address of Chainlink ETH/USD price feed
    /// @param _maxBankCapUsd Maximum total USD value the bank may hold (18 decimals)
    /// @param _maxWithdrawalPerTxUsd Maximum USD value withdrawable in one tx (18 decimals)
    /// @param _admin Address to be granted admin role
    constructor(
        address _usdcToken,
        address _ethUsdPriceFeed,
        uint256 _maxBankCapUsd,
        uint256 _maxWithdrawalPerTxUsd,
        address _admin
    ) {
        if (_usdcToken == address(0)) revert KipuBank_NonPositiveAmount();
        if (_ethUsdPriceFeed == address(0)) revert KipuBank_NonPositiveAmount();
        if (_maxBankCapUsd == 0) revert KipuBank_NonPositiveAmount();
        if (_maxWithdrawalPerTxUsd == 0) revert KipuBank_NonPositiveAmount();
        if (_admin == address(0)) revert KipuBank_NonPositiveAmount();
        
        i_usdcToken = _usdcToken;
        i_ethUsdPriceFeed = AggregatorV3Interface(_ethUsdPriceFeed);
        i_maxBankCapUsd = _maxBankCapUsd;
        i_maxWithdrawalPerTxUsd = _maxWithdrawalPerTxUsd;
        
        // Set up access control
        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(ADMIN_ROLE, _admin);
        _grantRole(OPERATOR_ROLE, _admin);
        
        // Initialize supported tokens
        s_supportedTokens[NATIVE_TOKEN] = true;
        s_tokenDecimals[NATIVE_TOKEN] = 18;
        
        // Add USDC as supported token
        s_supportedTokens[_usdcToken] = true;
        s_tokenDecimals[_usdcToken] = 6; // USDC has 6 decimals
    }

    // ============ EXTERNAL FUNCTIONS ============
    
    /// @notice Deposit native ETH into caller's vault
    /// @dev Emits {KipuBank_Deposit} event
    function depositEth() external payable nonReentrant whenNotPaused onlyPositiveAmount(msg.value) {
        _deposit(NATIVE_TOKEN, msg.value);
    }
    
    /// @notice Deposit ERC-20 tokens into caller's vault
    /// @param token Address of the ERC-20 token to deposit
    /// @param amount Amount of tokens to deposit
    /// @dev Emits {KipuBank_Deposit} event
    function depositToken(address token, uint256 amount) 
        external 
        nonReentrant 
        whenNotPaused 
        onlyPositiveAmount(amount) 
        onlySupportedToken(token) 
    {
        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        _deposit(token, amount);
    }
    
    /// @notice Withdraw ETH from caller's vault
    /// @param amount Amount of wei to withdraw
    /// @dev Emits {KipuBank_Withdraw} event
    function withdrawEth(uint256 amount) 
        external 
        nonReentrant 
        whenNotPaused 
        onlyPositiveAmount(amount) 
    {
        _withdraw(NATIVE_TOKEN, amount);
        _safeTransferEth(msg.sender, amount);
    }
    
    /// @notice Withdraw ERC-20 tokens from caller's vault
    /// @param token Address of the ERC-20 token to withdraw
    /// @param amount Amount of tokens to withdraw
    /// @dev Emits {KipuBank_Withdraw} event
    function withdrawToken(address token, uint256 amount) 
        external 
        nonReentrant 
        whenNotPaused 
        onlyPositiveAmount(amount) 
        onlySupportedToken(token) 
    {
        _withdraw(token, amount);
        IERC20(token).safeTransfer(msg.sender, amount);
    }

    // ============ ADMIN FUNCTIONS ============
    
    /// @notice Add a new supported token
    /// @param token Address of the token to add
    /// @param decimals Number of decimals for the token
    /// @dev Only callable by admin role
    function addSupportedToken(address token, uint8 decimals) 
        external 
        onlyRole(ADMIN_ROLE) 
    {
        if (token == address(0)) revert KipuBank_NonPositiveAmount();
        if (s_supportedTokens[token]) revert KipuBank_NonPositiveAmount();
        
        s_supportedTokens[token] = true;
        s_tokenDecimals[token] = decimals;
        
        emit KipuBank_TokenAdded(token, decimals);
    }
    
    /// @notice Remove a supported token
    /// @param token Address of the token to remove
    /// @dev Only callable by admin role
    function removeSupportedToken(address token) external onlyRole(ADMIN_ROLE) {
        if (!s_supportedTokens[token]) revert KipuBank_NonPositiveAmount();
        
        s_supportedTokens[token] = false;
        delete s_tokenDecimals[token];
        
        emit KipuBank_TokenRemoved(token);
    }
    
    /// @notice Pause the contract
    /// @dev Only callable by admin role
    function pause() external onlyRole(ADMIN_ROLE) {
        s_paused = true;
        emit KipuBank_Paused(msg.sender);
    }
    
    /// @notice Unpause the contract
    /// @dev Only callable by admin role
    function unpause() external onlyRole(ADMIN_ROLE) {
        s_paused = false;
        emit KipuBank_Unpaused(msg.sender);
    }
    
    /// @notice Emergency withdrawal of tokens
    /// @param token Address of the token to withdraw (address(0) for ETH)
    /// @param amount Amount to withdraw
    /// @param to Address to send tokens to
    /// @dev Only callable by admin role
    function emergencyWithdraw(address token, uint256 amount, address to) 
        external 
        onlyRole(ADMIN_ROLE) 
    {
        if (token == NATIVE_TOKEN) {
            _safeTransferEth(to, amount);
        } else {
            IERC20(token).safeTransfer(to, amount);
        }
        
        emit KipuBank_EmergencyWithdraw(token, amount, to);
    }

    // ============ VIEW FUNCTIONS ============
    
    /// @notice Get a client's vault balance for a specific token
    /// @param client Address to query
    /// @param token Token address to query (address(0) for ETH)
    /// @return balance Balance in token's native decimals
    function getBalance(address client, address token) external view returns (uint256) {
        return s_balances[client][token];
    }
    
    /// @notice Get a client's total balance in USD
    /// @param client Address to query
    /// @return totalBalanceUsd Total balance in USD (18 decimals)
    function getTotalBalanceUsd(address client) external view returns (uint256) {
        uint256 totalUsd = 0;
        
        // Calculate ETH balance in USD
        if (s_balances[client][NATIVE_TOKEN] > 0) {
            totalUsd += _convertToUsd(NATIVE_TOKEN, s_balances[client][NATIVE_TOKEN]);
        }
        
        // Calculate ERC-20 token balances in USD
        // Note: This is a simplified version. In production, you'd want to iterate through all supported tokens
        // or maintain a separate mapping of user tokens for gas efficiency
        
        return totalUsd;
    }
    
    /// @notice Returns global bank state
    /// @return totalNumberOfDeposits Total number of deposit operations
    /// @return totalNumberOfWithdrawals Total number of withdrawal operations
    /// @return currentBankBalanceUsd Current total bank balance in USD
    /// @return maxBankCapUsd Maximum bank cap in USD
    /// @return maxWithdrawalPerTxUsd Maximum withdrawal per transaction in USD
    /// @return paused Whether the contract is paused
    function getBankState()
        external
        view
        returns (
            uint256 totalNumberOfDeposits,
            uint256 totalNumberOfWithdrawals,
            uint256 currentBankBalanceUsd,
            uint256 maxBankCapUsd,
            uint256 maxWithdrawalPerTxUsd,
            bool paused
        )
    {
        return (
            s_totalNumberOfDeposits,
            s_totalNumberOfWithdrawals,
            s_currentBankBalanceUsd,
            i_maxBankCapUsd,
            i_maxWithdrawalPerTxUsd,
            s_paused
        );
    }
    
    /// @notice Check if a token is supported
    /// @param token Address of the token to check
    /// @return supported Whether the token is supported
    function isTokenSupported(address token) external view returns (bool) {
        return s_supportedTokens[token];
    }
    
    /// @notice Get token decimals
    /// @param token Address of the token
    /// @return decimals Number of decimals for the token
    function getTokenDecimals(address token) external view returns (uint8) {
        return s_tokenDecimals[token];
    }
    
    /// @notice Get current ETH/USD price from Chainlink
    /// @return price Current ETH price in USD (8 decimals)
    function getEthUsdPrice() external view returns (int256) {
        (, int256 price, , , ) = i_ethUsdPriceFeed.latestRoundData();
        return price;
    }

    // ============ INTERNAL FUNCTIONS ============
    
    /// @notice Internal deposit function
    /// @param token Address of the token being deposited
    /// @param amount Amount being deposited
    function _deposit(address token, uint256 amount) internal {
        uint256 usdValue = _convertToUsd(token, amount);
        
        // Check bank cap
        uint256 newBankBalanceUsd = s_currentBankBalanceUsd + usdValue;
        if (newBankBalanceUsd > i_maxBankCapUsd) {
            unchecked {
                uint256 availableUsd = i_maxBankCapUsd - s_currentBankBalanceUsd;
                revert KipuBank_ExceedsBankCap(usdValue, availableUsd);
            }
        }
        
        // Update state
        s_balances[msg.sender][token] += amount;
        unchecked {
            ++s_totalNumberOfDeposits;
        }
        s_currentBankBalanceUsd = newBankBalanceUsd;
        
        emit KipuBank_Deposit(
            msg.sender,
            token,
            amount,
            usdValue,
            _getTotalBalanceUsd(msg.sender)
        );
    }
    
    /// @notice Internal withdrawal function
    /// @param token Address of the token being withdrawn
    /// @param amount Amount being withdrawn
    function _withdraw(address token, uint256 amount) internal {
        uint256 balance = s_balances[msg.sender][token];
        if (amount > balance) revert KipuBank_InsufficientBalance(amount, balance);
        
        uint256 usdValue = _convertToUsd(token, amount);
        
        // Check withdrawal limit
        if (usdValue > i_maxWithdrawalPerTxUsd) {
            revert KipuBank_ExceedsWithdrawalLimit(usdValue, i_maxWithdrawalPerTxUsd);
        }
        
        // Update state
        unchecked {
            s_balances[msg.sender][token] = balance - amount;
            ++s_totalNumberOfWithdrawals;
            s_currentBankBalanceUsd -= usdValue;
        }
        
        emit KipuBank_Withdraw(
            msg.sender,
            token,
            amount,
            usdValue,
            _getTotalBalanceUsd(msg.sender)
        );
    }
    
    /// @notice Convert token amount to USD value
    /// @param token Address of the token
    /// @param amount Amount in token's native decimals
    /// @return usdValue USD value in 18 decimals
    function _convertToUsd(address token, uint256 amount) internal view returns (uint256) {
        if (amount == 0) return 0;
        
        if (token == NATIVE_TOKEN) {
            // Get ETH price from Chainlink
            (, int256 ethPrice, , , ) = i_ethUsdPriceFeed.latestRoundData();
            if (ethPrice <= 0) revert KipuBank_InvalidPriceFeed();
            
            // Convert wei to USD (ETH has 18 decimals, price feed has 8 decimals)
            // Result should be in 18 decimals
            return (amount * uint256(ethPrice)) / 1e8;
        } else {
            // For ERC-20 tokens, we need to get their price from a price feed
            // This is a simplified version - in production you'd have multiple price feeds
            // For now, we'll assume 1:1 with USDC for demonstration
            uint8 tokenDecimals = s_tokenDecimals[token];
            uint8 usdcDecimals = s_tokenDecimals[i_usdcToken];
            
            if (tokenDecimals >= usdcDecimals) {
                return amount / (10 ** (tokenDecimals - usdcDecimals));
            } else {
                return amount * (10 ** (usdcDecimals - tokenDecimals));
            }
        }
    }
    
    /// @notice Get total balance in USD for a client
    /// @param client Address of the client
    /// @return totalUsd Total balance in USD (18 decimals)
    function _getTotalBalanceUsd(address client) internal view returns (uint256) {
        uint256 totalUsd = 0;
        
        // Calculate ETH balance in USD
        if (s_balances[client][NATIVE_TOKEN] > 0) {
            totalUsd += _convertToUsd(NATIVE_TOKEN, s_balances[client][NATIVE_TOKEN]);
        }
        
        // Note: In production, you'd iterate through all supported tokens
        // or maintain a separate mapping for gas efficiency
        
        return totalUsd;
    }
    
    /// @notice Performs a safe low-level ETH transfer
    /// @param to Recipient address
    /// @param amount Amount of wei to send
    function _safeTransferEth(address to, uint256 amount) internal {
        (bool success, ) = payable(to).call{value: amount}("");
        if (!success) revert KipuBank_TransferFailed();
    }

    // ============ RECEIVE AND FALLBACK ============
    
    /// @notice Handles direct ETH deposits
    /// @dev Automatically deposits ETH into the sender's vault
    receive() external payable {
        if (msg.value > 0) {
            _deposit(NATIVE_TOKEN, msg.value);
        }
    }
    
    /// @notice Fallback function for calls to non-existent functions
    fallback() external payable {
        revert("KipuBankV2: Function not found");
    }
}
