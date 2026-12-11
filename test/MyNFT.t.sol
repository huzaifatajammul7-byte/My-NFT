// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console2} from "forge-std/Test.sol";
import {MyNFT} from "../src/MyNFT.sol";

contract MyNFTTest is Test {
    MyNFT public nft;

    address public owner = address(this);
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");

    string public constant NAME = "My NFT";
    string public constant SYMBOL = "MNFT";
    uint256 public constant MAX_SUPPLY = 100;
    uint256 public constant MINT_PRICE = 0.05 ether;
    string public constant BASE_URI = "ipfs://QmExample/";

    event Minted(address indexed to, uint256 indexed tokenId, uint256 quantity);
    event Withdrawn(address indexed to, uint256 amount);

    function setUp() public {
        nft = new MyNFT(NAME, SYMBOL, MAX_SUPPLY, MINT_PRICE, BASE_URI);
        vm.deal(alice, 100 ether);
        vm.deal(bob, 100 ether);
    }

    // ============ Deployment ============

    function test_Deployment() public view {
        assertEq(nft.name(), NAME);
        assertEq(nft.symbol(), SYMBOL);
        assertEq(nft.MAX_SUPPLY(), MAX_SUPPLY);
        assertEq(nft.mintPrice(), MINT_PRICE);
        assertEq(nft.totalMinted(), 0);
        assertEq(nft.owner(), owner);
        assertEq(nft.remainingSupply(), MAX_SUPPLY);
    }

    // ============ Minting ============

    function test_Mint() public {
        vm.prank(alice);
        vm.expectEmit(true, true, false, true);
        emit Minted(alice, 0, 1);
        nft.mint{value: MINT_PRICE}(1);

        assertEq(nft.totalMinted(), 1);
        assertEq(nft.ownerOf(0), alice);
        assertEq(nft.balanceOf(alice), 1);
        assertEq(address(nft).balance, MINT_PRICE);
    }

    function test_MintMultiple() public {
        vm.prank(alice);
        nft.mint{value: MINT_PRICE * 3}(3);

        assertEq(nft.totalMinted(), 3);
        assertEq(nft.ownerOf(0), alice);
        assertEq(nft.ownerOf(1), alice);
        assertEq(nft.ownerOf(2), alice);
        assertEq(nft.balanceOf(alice), 3);
    }

    function test_RevertWhen_InsufficientPayment() public {
        vm.prank(alice);
        vm.expectRevert(MyNFT.MyNFT__InsufficientPayment.selector);
        nft.mint{value: MINT_PRICE - 1}(1);
    }

    function test_RevertWhen_SoldOut() public {
        // Mint all via owner for speed
        nft.ownerMint(alice, MAX_SUPPLY);
        assertEq(nft.totalMinted(), MAX_SUPPLY);

        vm.prank(bob);
        vm.expectRevert(MyNFT.MyNFT__SoldOut.selector);
        nft.mint{value: MINT_PRICE}(1);
    }

    function test_RevertWhen_ExceedsMaxPerTx() public {
        vm.prank(alice);
        vm.expectRevert(MyNFT.MyNFT__ExceedsMaxPerTx.selector);
        nft.mint{value: MINT_PRICE * 11}(11);
    }

    function test_RevertWhen_ZeroQuantity() public {
        vm.prank(alice);
        vm.expectRevert(MyNFT.MyNFT__ExceedsMaxPerTx.selector);
        nft.mint{value: 0}(0);
    }

    // ============ Owner Mint ============

    function test_OwnerMint() public {
        nft.ownerMint(bob, 5);
        assertEq(nft.totalMinted(), 5);
        assertEq(nft.balanceOf(bob), 5);
        assertEq(nft.ownerOf(0), bob);
    }

    function test_RevertWhen_NonOwnerMintsFree() public {
        vm.prank(alice);
        vm.expectRevert();
        nft.ownerMint(alice, 1);
    }

    function test_RevertWhen_OwnerMintZeroAddress() public {
        vm.expectRevert(MyNFT.MyNFT__ZeroAddress.selector);
        nft.ownerMint(address(0), 1);
    }

    // ============ Token URI ============

    function test_TokenURI() public {
        vm.prank(alice);
        nft.mint{value: MINT_PRICE}(1);

        string memory uri = nft.tokenURI(0);
        assertEq(uri, string(abi.encodePacked(BASE_URI, "0.json")));
    }

    function test_SetBaseURI() public {
        vm.prank(alice);
        nft.mint{value: MINT_PRICE}(1);

        nft.setBaseURI("ipfs://NewCID/");
        assertEq(nft.tokenURI(0), "ipfs://NewCID/0.json");
    }

    function test_RevertWhen_TokenURINonexistent() public {
        vm.expectRevert();
        nft.tokenURI(999);
    }

    // ============ Withdrawal ============

    function test_Withdraw() public {
        vm.prank(alice);
        nft.mint{value: MINT_PRICE * 2}(2);

        // Use a dedicated payable recipient as owner for clean balance check
        address payable recipient = payable(makeAddr("treasury"));
        nft.transferOwnership(recipient);

        uint256 balBefore = recipient.balance;
        vm.prank(recipient);
        vm.expectEmit(true, false, false, true);
        emit Withdrawn(recipient, MINT_PRICE * 2);
        nft.withdraw();

        assertEq(address(nft).balance, 0);
        assertEq(recipient.balance, balBefore + MINT_PRICE * 2);
    }

    function test_RevertWhen_NonOwnerWithdraws() public {
        vm.prank(alice);
        nft.mint{value: MINT_PRICE}(1);

        vm.prank(alice);
        vm.expectRevert();
        nft.withdraw();
    }

    // ============ Transfer ============

    function test_Transfer() public {
        vm.prank(alice);
        nft.mint{value: MINT_PRICE}(1);

        vm.prank(alice);
        nft.transferFrom(alice, bob, 0);

        assertEq(nft.ownerOf(0), bob);
        assertEq(nft.balanceOf(alice), 0);
        assertEq(nft.balanceOf(bob), 1);
    }

    function test_SafeTransfer() public {
        vm.prank(alice);
        nft.mint{value: MINT_PRICE}(1);

        vm.prank(alice);
        nft.safeTransferFrom(alice, bob, 0);

        assertEq(nft.ownerOf(0), bob);
    }

    // ============ Admin ============

    function test_SetMintPrice() public {
        nft.setMintPrice(0.1 ether);
        assertEq(nft.mintPrice(), 0.1 ether);
    }

    function test_RevertWhen_NonOwnerSetsPrice() public {
        vm.prank(alice);
        vm.expectRevert();
        nft.setMintPrice(0.1 ether);
    }

    // ============ Fuzz ============

    function testFuzz_Mint(uint256 quantity) public {
        quantity = bound(quantity, 1, 10);
        uint256 cost = MINT_PRICE * quantity;

        vm.prank(alice);
        nft.mint{value: cost}(quantity);

        assertEq(nft.balanceOf(alice), quantity);
        assertEq(nft.totalMinted(), quantity);
    }

    function testFuzz_OwnerMint(uint256 quantity) public {
        quantity = bound(quantity, 1, MAX_SUPPLY);
        nft.ownerMint(bob, quantity);
        assertEq(nft.balanceOf(bob), quantity);
        assertEq(nft.totalMinted(), quantity);
    }

    // ============ Edge ============

    function test_MintUntilSoldOut() public {
        // mint 10 at a time
        for (uint256 i = 0; i < 10; i++) {
            vm.prank(alice);
            nft.mint{value: MINT_PRICE * 10}(10);
        }
        assertEq(nft.totalMinted(), MAX_SUPPLY);
        assertEq(nft.remainingSupply(), 0);

        vm.prank(bob);
        vm.expectRevert(MyNFT.MyNFT__SoldOut.selector);
        nft.mint{value: MINT_PRICE}(1);
    }

    function test_Exists() public {
        assertFalse(nft.exists(0));
        vm.prank(alice);
        nft.mint{value: MINT_PRICE}(1);
        assertTrue(nft.exists(0));
    }
}
