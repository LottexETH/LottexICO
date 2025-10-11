# 💎 Lottex ICO – Decentralized Token Sale Contract

**Fully on-chain ICO smart contract for the Lottex ecosystem.**  
The Lottex ICO enables a transparent, immutable, and permissionless token sale on the Ethereum blockchain — no intermediaries, no custodians, and no manual control.

---

## 🔥 Overview

LottexICO is the **official token sale contract** for the **Lottex (LTX)** token.  
It is designed to securely manage all stages of the ICO, from the sale start to the distribution of tokens, with full on-chain transparency.

Every transaction, allocation, and fund movement is executed directly on Ethereum via smart contracts, ensuring:
- 100% decentralized sale process  
- Immutable and verifiable transactions  
- Multi-token payment support (ETH, USDT, etc.)  
- Instant token distribution to participants  
- Automatic enforcement of start and end times  

---

## 🧱 Contract Details

| Parameter | Description |
|------------|-------------|
| **Contract Name** | `LottexICO` |
| **Network** | Ethereum Mainnet |
| **Token Sold** | LTX (`0x08900bfdc7fd48B2E6AA9Cfef30a7bd541CAf9D8`) |
| **Treasury Wallet** | `0x930645320e9d88B08E4B8F4753787A5d5e7b4Fc1` |
| **Start Timestamp** | `1760103612` |
| **End Timestamp** | `1765546812` |
| **Hard Cap** | 40,000,000 LTX |
| **Price** | 1 ETH = 35,000 LTX (approx. $0.10/LTX) |
| **Accepted Payments** | ETH, USDT, other ERC-20s (configured via `setPaymentToken`) |

---

## ⚙️ Functions

### 🔸 `setPaymentToken(address erc20, uint256 tokensPerUnit)`
Allows the owner to configure a new ERC-20 token as payment.
```solidity
require(erc20 != address(0), "invalid token");
require(tokensPerUnit > 0, "invalid rate");
```
Each token can have its own price ratio (tokens per 1 unit of payment).

---

### 🔸 `buyTokens(address paymentToken, uint256 amount)`
Allows participants to purchase LTX using a supported token or native ETH.
- Validates the ICO time window  
- Transfers payment to the treasury  
- Sends the corresponding amount of LTX instantly  

---

### 🔸 `withdrawUnsoldTokens()`
After the ICO ends, the owner can withdraw any remaining LTX tokens.

---

## 🚀 Deployment

### Prerequisites
- Node.js ≥ 18  
- Hardhat or Foundry  
- MetaMask or Ledger  
- RPC via Infura, Alchemy, or Ankr

### Setup
```bash
git clone https://github.com/lottex-official/lottex-ico.git
cd lottex-ico
npm install
```

### Compile
```bash
npx hardhat compile
```

### Deploy
```bash
npx hardhat run scripts/deploy.js --network mainnet
```
> For test deployments, use `--network sepolia`.

---

## 💰 Token Information (LTX)

| Field | Value |
|--------|--------|
| **Name** | Lottex Token |
| **Symbol** | LTX |
| **Total Supply** | 50,000,000 LTX |
| **Decimals** | 18 |
| **Contract Address** | `0x08900bfdc7fd48B2E6AA9Cfef30a7bd541CAf9D8` |

---

## 🧩 Architecture

```
LTX Token  (ERC-20)
     │
     ├──> LottexICO.sol
     │       ├── Handles token sale
     │       ├── Manages accepted payment tokens
     │       └── Sends payments to treasury
     │
     └──> Treasury Wallet
             └── Receives ETH and ERC-20 funds
```

---

## 🔒 Security

- Built with OpenZeppelin standards  
- Custom Errors (gas-optimized)  
- No revert strings (saves gas)  
- Owner-only configuration functions  
- Hardcoded start/end times (immutable period)  
- Treasury wallet separate from deployer wallet  
- Safe interaction with ERC-20 tokens  

> Always verify the contract on Etherscan before sending funds.

---

## 🌐 Links

- **Website:** [https://lottex.io](https://lottex.io)  
- **ICO Page:** [https://lottex.io/ico](https://lottex.io/ico)  
- **Etherscan:** [View Contract](https://etherscan.io/address/0x035966AdeBB0062eeDf550bBD6f4c0f863C1DE45)  
- **Token:** [LTX on Etherscan](https://etherscan.io/token/0x08900bfdc7fd48B2E6AA9Cfef30a7bd541CAf9D8)  
- **Twitter (X):** [@lottex_official](https://x.com/lottex_official)

---

## 📜 License

This project is licensed under the **MIT License**.  
See the [LICENSE](LICENSE) file for details.

---

## ⚠️ Disclaimer

This contract is fully decentralized and immutable once deployed.  
No refunds, reversals, or manual corrections are possible.  
Always verify contract addresses before interacting.

---

**© 2025 Lottex. All rights reserved.**
