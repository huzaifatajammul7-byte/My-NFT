# MyNFT – ERC721 NFT Collection (Foundry)

A complete, secure ERC721 NFT smart contract with paid public minting, max supply, metadata, and owner controls.

## Project Structure

```
MyNFT/
├── src/MyNFT.sol
├── test/MyNFT.t.sol
├── script/MyNFT.s.sol
├── lib/
├── foundry.toml
├── .env.example
└── README.md
```

## Features

- Full ERC721 (OpenZeppelin)
- Configurable max supply
- Paid public mint (`mint`) with ETH
- Owner free mint (`ownerMint`) for team/airdrops
- Base URI + `tokenURI` (appends `tokenId.json`)
- Max per transaction limit
- Owner withdrawal of ETH
- ReentrancyGuard on mint & withdraw
- Custom errors + events
- Ownable access control

## ERC721 Basics

- **NFT Ownership**: Each tokenId has exactly one owner (`ownerOf`).
- **Token IDs**: Sequential starting from 0.
- **Metadata**: `tokenURI(tokenId)` returns a URI pointing to JSON metadata (name, description, image…).
- **Safe Minting**: `_safeMint` checks that the recipient can receive ERC721 tokens (implements `onERC721Received` if contract).

## Build & Test (WSL / Ubuntu)

```bash
cd MyNFT
forge build
forge test
forge test -vvv
forge test --gas-report
```

## Local Deployment (Anvil)

```bash
anvil

export PRIVATE_KEY=0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80
forge script script/MyNFT.s.sol:MyNFTScript \
  --rpc-url http://127.0.0.1:8545 --broadcast -vvvv
```

## Sepolia Deployment

```bash
cp .env.example .env
# fill PRIVATE_KEY, SEPOLIA_RPC_URL, ETHERSCAN_API_KEY

source .env
forge script script/MyNFT.s.sol:MyNFTScript \
  --rpc-url $SEPOLIA_RPC_URL --broadcast --verify \
  --etherscan-api-key $ETHERSCAN_API_KEY -vvvv
```

## Security Notes

- Reentrancy protection on `mint` and `withdraw`
- Checks-effects-interactions pattern
- Max supply hard cap
- Only owner can withdraw or change price/URI
- Custom errors for gas efficiency

## License

MIT
