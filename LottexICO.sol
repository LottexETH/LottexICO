// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * LottexICO - ETH (Chainlink dynamic) + ERC20 fixed
 *
 * - Fixed token price in USD (8 decimals) → e.g., $0.10 = 10_000_000
 * - ETH price dynamically converted via Chainlink ETH/USD feed (8 decimals)
 * - ERC20 (USDT/USDC) uses fixed rate: tokensPerUnit = LTX per 1 unit (scaled to 1e18)
 * - Hard cap in LTX (18 decimals) across all purchases (ETH + ERC20)
 *
 * Front-end helpers:
 *  - quoteEthToLtx(wei) and quoteErc20ToLtx(token, amount) for live estimates
 *  - getETHPrice() to show the Chainlink price used on-chain
 */

import "./ltx.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";

// Chainlink
import "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

contract LottexICO is ReentrancyGuard, Ownable {
    using SafeERC20 for IERC20;

    // ===== Base config =====
    LTX public immutable token;                  // LTX being sold (assumed 18 decimals)
    address payable public immutable treasury;   // where funds are forwarded

    // ===== LTX price in USD (8 decimals) + Chainlink =====
    AggregatorV3Interface public immutable ethUsdFeed; 
    uint8 private constant FEED_DECIMALS_REQUIRED = 8; // require 8 decimals feed
    uint256 public ltxPriceUsd1e8;                      // e.g., $0.10 = 10_000_000
    uint256 public maxStaleTime = 3 hours;              // max stale price tolerance

    // ===== ERC20 tokens accepted (e.g., USDT/USDC) =====
    struct PaymentInfo {
        uint256 tokensPerUnit; // LTX per 1 ERC20 unit (scaled to 1e18)
        bool enabled;
    }
    mapping(address => PaymentInfo) public paymentTokens;

    // ===== Sale window & accounting =====
    uint256 public startTime;
    uint256 public endTime;
    uint256 public tokensSold;     // total LTX sold (18 decimals)
    uint256 public hardCapTokens;  // total cap in LTX (18 decimals)
    bool public finalized;
    bool public paused;

    // ===== Events =====
    event TokensPurchasedETH(address indexed buyer, uint256 ethWei, uint256 ltxAmount, uint256 ethUsd1e8);
    event TokensPurchasedERC20(address indexed buyer, address indexed erc20, uint256 paidAmount, uint256 ltxAmount);
    event WindowUpdated(uint256 start, uint256 end);
    event PausedToggled(bool isPaused);
    event ICOFinalized(bool success);
    event PriceLtxUsdUpdated(uint256 oldPrice, uint256 newPrice);
    event MaxStaleTimeUpdated(uint256 oldS, uint256 newS);
    event PaymentTokenSet(address indexed erc20, uint256 tokensPerUnit);
    event PaymentTokenDisabled(address indexed erc20);

    constructor(
        address _token,
        address payable _treasury,
        address _ethUsdFeed,          // Chainlink feed (mainnet: 0x5f4e...8419)
        uint256 _ltxPriceUsd1e8,      // e.g., $0.10 = 10_000_000
        uint256 _startTime,
        uint256 _endTime,
        uint256 _hardCapTokens
    ) {
        require(_token != address(0), "invalid token");
        require(_treasury != address(0), "invalid treasury");
        require(_ethUsdFeed != address(0), "invalid feed");
        require(_ltxPriceUsd1e8 > 0, "invalid price");
        require(_startTime < _endTime, "invalid time");
        require(_hardCapTokens > 0, "invalid cap");

        token = LTX(_token);
        treasury = _treasury;
        ethUsdFeed = AggregatorV3Interface(_ethUsdFeed);

        require(ethUsdFeed.decimals() == FEED_DECIMALS_REQUIRED, "feed must be 8 decimals");

        ltxPriceUsd1e8 = _ltxPriceUsd1e8;
        startTime = _startTime;
        endTime = _endTime;
        hardCapTokens = _hardCapTokens;
    }

    // ===== Modifiers =====
    modifier onlyWhileOpen() {
        require(block.timestamp >= startTime && block.timestamp <= endTime, "ICO not active");
        require(!finalized, "ICO finalized");
        require(!paused, "ICO paused");
        _;
    }

    // ===== Admin =====
    function setWindow(uint256 _start, uint256 _end) external onlyOwner {
        require(_start < _end, "invalid time");
        startTime = _start;
        endTime = _end;
        emit WindowUpdated(_start, _end);
    }

    function togglePause() external onlyOwner {
        paused = !paused;
        emit PausedToggled(paused);
    }

    function setLtxPriceUsd(uint256 newPrice1e8) external onlyOwner {
        require(newPrice1e8 > 0, "invalid price");
        emit PriceLtxUsdUpdated(ltxPriceUsd1e8, newPrice1e8);
        ltxPriceUsd1e8 = newPrice1e8;
    }

    function setMaxStaleTime(uint256 s) external onlyOwner {
        emit MaxStaleTimeUpdated(maxStaleTime, s);
        maxStaleTime = s;
    }

    // Accept or adjust ERC20 tokens (e.g., USDT, USDC)
    function setPaymentToken(address erc20, uint256 tokensPerUnit) external onlyOwner {
        require(erc20 != address(0), "invalid token");
        require(tokensPerUnit > 0, "invalid rate");
        paymentTokens[erc20] = PaymentInfo({ tokensPerUnit: tokensPerUnit, enabled: true });
        emit PaymentTokenSet(erc20, tokensPerUnit);
    }

    function disablePaymentToken(address erc20) external onlyOwner {
        paymentTokens[erc20].enabled = false;
        emit PaymentTokenDisabled(erc20);
    }

    // ===== Price feed (Chainlink ETH/USD) =====
    function getETHPrice() public view returns (uint256) {
        (
            uint80 roundId,
            int256 price,
            ,               
            uint256 updatedAt,
            uint80 answeredInRound
        ) = ethUsdFeed.latestRoundData();

        require(price > 0, "invalid price");
        require(answeredInRound >= roundId, "stale round");
        require(block.timestamp - updatedAt <= maxStaleTime, "price stale");

        return uint256(price); // 8 decimals
    }

    // ===== Quotes (for front-end) =====
    function quoteEthToLtx(uint256 ethWei) public view returns (uint256 ltxAmount) {
        if (ethWei == 0) return 0;
        uint256 ethUsd1e8 = getETHPrice(); 
        ltxAmount = (ethWei * ethUsd1e8) / ltxPriceUsd1e8; 
    }

    function quoteErc20ToLtx(address erc20, uint256 payAmount) public view returns (uint256 ltxAmount) {
        if (payAmount == 0) return 0;
        PaymentInfo memory info = paymentTokens[erc20];
        if (!info.enabled || info.tokensPerUnit == 0) return 0;

        uint8 dec = IERC20Metadata(erc20).decimals();
        ltxAmount = (payAmount * info.tokensPerUnit) / (10 ** dec); 
    }

    // ===== Purchase functions =====

    // ETH → LTX (dynamic price via Chainlink)
    function buyWithETH() external payable nonReentrant onlyWhileOpen {
        require(msg.value > 0, "zero ETH");

        uint256 ethUsd1e8 = getETHPrice(); 
        uint256 ltxAmount = (msg.value * ethUsd1e8) / ltxPriceUsd1e8; 
        require(ltxAmount > 0, "too small");

        tokensSold += ltxAmount;
        require(tokensSold <= hardCapTokens, "hardcap reached");

        require(token.balanceOf(address(this)) >= ltxAmount, "insufficient ICO balance");
        require(token.transfer(msg.sender, ltxAmount), "token transfer failed");

        (bool ok, ) = treasury.call{ value: msg.value }("");
        require(ok, "ETH transfer failed");

        emit TokensPurchasedETH(msg.sender, msg.value, ltxAmount, ethUsd1e8);
    }

    // ERC20 (e.g., USDT/USDC) → LTX (fixed rate)
    function buyWithERC20(address erc20, uint256 payAmount) external nonReentrant onlyWhileOpen {
        PaymentInfo memory info = paymentTokens[erc20];
        require(info.enabled, "token not accepted");
        require(payAmount > 0, "zero amount");

        uint8 payDec = IERC20Metadata(erc20).decimals();
        uint256 ltxAmount = (payAmount * info.tokensPerUnit) / (10 ** payDec);
        require(ltxAmount > 0, "too small");

        tokensSold += ltxAmount;
        require(tokensSold <= hardCapTokens, "hardcap reached");

        IERC20(erc20).safeTransferFrom(msg.sender, treasury, payAmount);

        require(token.balanceOf(address(this)) >= ltxAmount, "insufficient ICO balance");
        require(token.transfer(msg.sender, ltxAmount), "token transfer failed");

        emit TokensPurchasedERC20(msg.sender, erc20, payAmount, ltxAmount);
    }

    // ===== Finalization and withdrawal =====
    function finalizeICO() external onlyOwner {
        require(block.timestamp > endTime || tokensSold >= hardCapTokens, "not ended");
        require(!finalized, "already finalized");
        finalized = true;
        emit ICOFinalized(true);
    }

    function withdrawUnsold(address to) external onlyOwner {
        require(finalized, "not finalized");
        address recipient = (to == address(0)) ? treasury : payable(to);
        uint256 bal = token.balanceOf(address(this));
        if (bal > 0) {
            require(token.transfer(recipient, bal), "token transfer failed");
        }
    }

    // ===== Safeguard =====
    receive() external payable {
        revert("use buyWithETH()");
    }
}
