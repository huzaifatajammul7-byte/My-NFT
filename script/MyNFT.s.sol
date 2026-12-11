// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {MyNFT} from "../src/MyNFT.sol";

/**
 * @title MyNFTScript
 * @notice Deployment script for MyNFT.
 *
 * Anvil:
 *   export PRIVATE_KEY=0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80
 *   forge script script/MyNFT.s.sol:MyNFTScript --rpc-url http://127.0.0.1:8545 --broadcast
 *
 * Sepolia:
 *   source .env
 *   forge script script/MyNFT.s.sol:MyNFTScript --rpc-url $SEPOLIA_RPC_URL --broadcast --verify
 */
contract MyNFTScript is Script {
    string public constant NAME = "My NFT";
    string public constant SYMBOL = "MNFT";
    uint256 public constant MAX_SUPPLY = 10_000;
    uint256 public constant MINT_PRICE = 0.05 ether;
    string public constant BASE_URI = "ipfs://QmYourCID/";

    function setUp() public {}

    function run() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");

        vm.startBroadcast(deployerPrivateKey);

        MyNFT nft = new MyNFT(NAME, SYMBOL, MAX_SUPPLY, MINT_PRICE, BASE_URI);

        console2.log("MyNFT deployed at:", address(nft));
        console2.log("Name:", nft.name());
        console2.log("Symbol:", nft.symbol());
        console2.log("Max Supply:", nft.MAX_SUPPLY());
        console2.log("Mint Price (wei):", nft.mintPrice());
        console2.log("Owner:", nft.owner());

        vm.stopBroadcast();
    }
}
