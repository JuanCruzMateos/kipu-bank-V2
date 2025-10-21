# KipuBank V2 - Advanced Multi-Token Banking Contract

A sophisticated decentralized banking smart contract built on Ethereum with advanced features including multi-token support, access control, Chainlink price feeds, and enhanced security mechanisms.

# Deployment
* Contract [0x1c2F52f205b46EB0466D0Ec9C1d46F8f6b2c54e1](https://sepolia.etherscan.io/address/0x1c2f52f205b46eb0466d0ec9c1d46f8f6b2c54e1)

## 🚀 New Features in V2

### Multi-Token Support
- **Native ETH**: Continue supporting Ethereum deposits and withdrawals
- **ERC-20 Tokens**: Support for any ERC-20 token with configurable decimals
- **Unified Accounting**: All tokens are converted to USD for internal accounting
- **Dynamic Token Management**: Add/remove supported tokens through admin functions

### Access Control & Security
- **Role-Based Access Control**: Using OpenZeppelin's AccessControl
  - `ADMIN_ROLE`: Full administrative control
  - `OPERATOR_ROLE`: Operational functions
- **Reentrancy Protection**: Prevents reentrancy attacks
- **Emergency Controls**: Pause/unpause functionality
- **Emergency Withdrawal**: Admin can recover funds in emergencies

### Chainlink Integration
- **Price Feeds**: Real-time ETH/USD price conversion
- **USD-Based Limits**: All limits and caps are in USD for consistency
- **Price Validation**: Ensures price feed data is fresh and valid

### Enhanced Security Patterns
- **Checks-Effects-Interactions**: Proper state management
- **Safe Token Transfers**: Using OpenZeppelin's SafeERC20
- **Input Validation**: Comprehensive validation of all inputs
- **Custom Errors**: Gas-efficient error handling

## 📋 Contract Architecture

### Core Components

#### State Management
```solidity
// Multi-token balance tracking
mapping(address => mapping(address => uint256)) private s_balances;

// Token support and configuration
mapping(address => bool) private s_supportedTokens;
mapping(address => uint8) private s_tokenDecimals;

// USD-based accounting
uint256 private s_currentBankBalanceUsd;
```

#### Access Control
```solidity
bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
```

#### Price Feed Integration
```solidity
AggregatorV3Interface public immutable i_ethUsdPriceFeed;
```

## 🔧 Key Functions

### User Functions

#### Deposit Functions
```solidity
// Deposit native ETH
function depositEth() external payable;

// Deposit ERC-20 tokens
function depositToken(address token, uint256 amount) external;
```

#### Withdrawal Functions
```solidity
// Withdraw native ETH
function withdrawEth(uint256 amount) external;

// Withdraw ERC-20 tokens
function withdrawToken(address token, uint256 amount) external;
```

### Admin Functions

#### Token Management
```solidity
// Add supported token
function addSupportedToken(address token, uint8 decimals) external;

// Remove supported token
function removeSupportedToken(address token) external;
```

#### Emergency Controls
```solidity
// Pause contract
function pause() external;

// Unpause contract
function unpause() external;

// Emergency withdrawal
function emergencyWithdraw(address token, uint256 amount, address to) external;
```

### View Functions

#### Balance Queries
```solidity
// Get balance for specific token
function getBalance(address client, address token) external view returns (uint256);

// Get total balance in USD
function getTotalBalanceUsd(address client) external view returns (uint256);
```

#### System Information
```solidity
// Get bank state
function getBankState() external view returns (...);

// Check token support
function isTokenSupported(address token) external view returns (bool);

// Get current ETH price
function getEthUsdPrice() external view returns (int256);
```

## 🛡️ Security Features

### Access Control
- **Role-based permissions** prevent unauthorized access
- **Admin functions** are protected by role requirements
- **Emergency controls** allow quick response to threats

### Reentrancy Protection
- **ReentrancyGuard** prevents reentrancy attacks
- **Checks-Effects-Interactions** pattern ensures safe state updates

### Input Validation
- **Amount validation** prevents zero/negative amounts
- **Token validation** ensures only supported tokens
- **Balance validation** prevents over-withdrawal

### Price Feed Security
- **Stale data detection** prevents using outdated prices
- **Price validation** ensures positive prices
- **Decentralized oracles** reduce single points of failure

## 📊 Events & Monitoring

### Deposit Events
```solidity
event KipuBank_Deposit(
    address indexed client,
    address indexed token,
    uint256 amount,
    uint256 usdValue,
    uint256 totalBalanceUsd
);
```

### Withdrawal Events
```solidity
event KipuBank_Withdraw(
    address indexed client,
    address indexed token,
    uint256 amount,
    uint256 usdValue,
    uint256 totalBalanceUsd
);
```

### Admin Events
```solidity
event KipuBank_TokenAdded(address indexed token, uint8 decimals);
event KipuBank_TokenRemoved(address indexed token);
event KipuBank_Paused(address account);
event KipuBank_Unpaused(address account);
```

## 🚀 Deployment

### Prerequisites
```bash
npm install
```

### Environment Setup
Create a `.env` file:
```env
SEPOLIA_RPC_URL=your_sepolia_rpc_url
PRIVATE_KEY=your_private_key
ETHERSCAN_API_KEY=your_etherscan_api_key
```

### Deploy to Sepolia
```bash
npx hardhat run scripts/deploy.js --network sepolia
```

### Verify Contract
```bash
npx hardhat verify --network sepolia <CONTRACT_ADDRESS> <CONSTRUCTOR_ARGS>
```

## 🧪 Testing

### Run Tests
```bash
npx hardhat test
```

### Test Coverage
```bash
npx hardhat coverage
```

### Gas Reporting
```bash
REPORT_GAS=true npx hardhat test
```

## 📈 Gas Optimizations

### Immutable Variables
- Configuration parameters are immutable
- Reduces gas costs for frequent access

### Packed Structs
- Efficient storage layout
- Reduced storage costs

### Custom Errors
- More gas-efficient than require statements
- Better error messages

### Unchecked Arithmetic
- Used where overflow is impossible
- Reduces gas costs

## 🔍 Monitoring & Analytics

### Key Metrics
- **Total Deposits**: Number of deposit operations
- **Total Withdrawals**: Number of withdrawal operations
- **Bank Balance**: Current total balance in USD
- **Token Support**: Number of supported tokens

### Price Monitoring
- **ETH/USD Price**: Real-time price from Chainlink
- **Price Updates**: Monitor price feed updates
- **Stale Data**: Detect and handle stale price data

## ⚠️ Security Considerations

### Audit Requirements
- **Professional Audit**: Required before mainnet deployment
- **Code Review**: Thorough review of all functions
- **Penetration Testing**: Test for vulnerabilities

### Risk Management
- **Multi-signature**: Consider multi-sig for admin functions
- **Timelock**: Implement timelock for critical changes
- **Monitoring**: Continuous monitoring of contract state

### Emergency Procedures
- **Pause Mechanism**: Quick response to threats
- **Emergency Withdrawal**: Recovery of funds if needed
- **Role Management**: Proper role assignment and rotation

## 🔄 Upgrade Path

### Proxy Pattern
- Consider using upgradeable proxies for future improvements
- Maintain state while upgrading logic
- Careful consideration of storage layout

### Migration Strategy
- Plan for data migration if needed
- User notification and consent
- Gradual rollout and testing

## 📚 Documentation

### NatSpec Comments
- Comprehensive function documentation
- Parameter descriptions
- Return value explanations
- Usage examples

### Code Comments
- Inline comments for complex logic
- Security considerations
- Gas optimization notes

## 🤝 Contributing

### Development Setup
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

### Code Standards
- Follow Solidity style guide
- Add comprehensive tests
- Update documentation
- Ensure security best practices

## 📄 License

MIT License - see contract header for details.

## 👥 Team

- **Author**: juancruzmateos
- **Course**: Distributed Systems - Ethereum Smart Contract Development

## ✅ Requirements Checklist

### Smart Contract Requirements (`/src/contracts/KipuBankV2.sol`)

#### ✅ Control de Acceso
- [x] Import de `AccessControl` de OpenZeppelin
- [x] Declaración de roles: `ADMIN_ROLE` y `OPERATOR_ROLE`
- [x] Herencia de `AccessControl`
- [x] Funciones protegidas con `onlyRole()`
- [x] Configuración de roles en el constructor

#### ✅ Declaraciones de Tipos
- [x] `bytes32` para roles
- [x] `uint256`, `uint128`, `uint8` para diferentes precisiones
- [x] `address` para direcciones de tokens y usuarios
- [x] `bool` para estados booleanos
- [x] `int256` para precios de Chainlink
- [x] `mapping` para estructuras de datos complejas

#### ✅ Instancia del Oráculo Chainlink
- [x] Import de `AggregatorV3Interface`
- [x] Variable immutable `i_ethUsdPriceFeed`
- [x] Inicialización en el constructor
- [x] Uso en función `getEthUsdPrice()`
- [x] Uso en función `_convertToUsd()`

#### ✅ Variables Constant
- [x] Variables `constant`: `ADMIN_ROLE`, `OPERATOR_ROLE`, `NATIVE_TOKEN`
- [x] Variables `immutable`: `i_usdcToken`, `i_ethUsdPriceFeed`, `i_maxBankCapUsd`, `i_maxWithdrawalPerTxUsd`

#### ✅ Mappings anidados
- [x] `mapping(address => mapping(address => uint256)) private s_balances`
- [x] Permite rastrear balances por cliente y por token

#### ✅ Función de conversión de decimales y valores
- [x] Función `_convertToUsd()` con manejo de diferentes decimales
- [x] Conversión matemática para ETH (18 decimals) y Chainlink (8 decimals)
- [x] Manejo de tokens ERC-20 con decimales variables
- [x] Validación de precios y manejo de errores

### README.md Requirements

#### ✅ Explicación a alto nivel de las mejoras
- [x] Sección "🚀 New Features in V2"
- [x] Descripción de soporte multi-token
- [x] Explicación de control de acceso y seguridad
- [x] Integración con Chainlink
- [x] Patrones de seguridad mejorados

#### ✅ Instrucciones de despliegue e interacción
- [x] Sección "🚀 Deployment" con prerequisitos
- [x] Configuración de variables de entorno
- [x] Comandos de despliegue a Sepolia
- [x] Verificación de contratos
- [x] Sección "🧪 Testing" con comandos de prueba

#### ✅ Notas sobre decisiones de diseño importantes o trade-offs
- [x] Sección "🛡️ Security Features" con consideraciones de seguridad
- [x] Sección "📈 Gas Optimizations" con optimizaciones de gas
- [x] Sección "⚠️ Security Considerations" con requisitos de auditoría
- [x] Sección "🔄 Upgrade Path" con estrategias de migración
- [x] Sección "🔍 Monitoring & Analytics" con métricas clave

### Additional Features Implemented

#### ✅ Funcionalidades Adicionales
- [x] **ReentrancyGuard**: Protección contra ataques de reentrancia
- [x] **SafeERC20**: Transferencias seguras de tokens ERC-20
- [x] **Custom Errors**: Manejo eficiente de errores
- [x] **Events**: Sistema completo de eventos para monitoreo
- [x] **Emergency Controls**: Funciones de pausa y retiro de emergencia
- [x] **Multi-token Support**: Soporte para ETH y tokens ERC-20
- [x] **USD-based Accounting**: Contabilidad unificada en USD
- [x] **Price Feed Integration**: Integración con oráculos de precios
- [x] **Access Control**: Sistema de roles y permisos
- [x] **Input Validation**: Validación exhaustiva de entradas
- [x] **Gas Optimizations**: Optimizaciones para reducir costos de gas
- [x] **Comprehensive Documentation**: Documentación NatSpec completa

### 📊 Implementation Summary

| Requirement | Status | Implementation Details |
|------------|--------|----------------------|
| **Control de Acceso** | ✅ Complete | OpenZeppelin AccessControl with ADMIN_ROLE and OPERATOR_ROLE |
| **Declaraciones de Tipos** | ✅ Complete | Multiple types: bytes32, uint256, uint128, uint8, address, bool, int256 |
| **Oráculo Chainlink** | ✅ Complete | AggregatorV3Interface with ETH/USD price feed integration |
| **Variables Constant** | ✅ Complete | Constant roles and immutable configuration parameters |
| **Mappings Anidados** | ✅ Complete | Nested mapping for client => token => balance tracking |
| **Conversión Decimales** | ✅ Complete | _convertToUsd() function with multi-decimal support |
| **README Explicación** | ✅ Complete | High-level explanation of V2 improvements and features |
| **README Despliegue** | ✅ Complete | Deployment instructions and interaction guidelines |
| **README Decisiones** | ✅ Complete | Design decisions, trade-offs, and security considerations |

---

## 🔗 Links

- **Original Contract**: [KipuBank V1](https://sepolia.etherscan.io/address/0x5B6F8ba81b94CB6b3226F803ed9ea6676Ca43AE1)
- **Documentation**: [GitHub Repository](https://github.com/your-username/kipu-bank-v2)
- **Issues**: [GitHub Issues](https://github.com/your-username/kipu-bank-v2/issues)

---

**⚠️ Disclaimer**: This contract is for educational purposes only. It has not been audited and should not be used in production without proper security audits and testing.
