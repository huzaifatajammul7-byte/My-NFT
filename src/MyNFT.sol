// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title MyNFT
 * @notice ERC721 NFT collection with paid minting, max supply, metadata, and owner controls.
 * @dev Self-contained implementation of the ERC721 standard (compatible with wallets & marketplaces)
 *      plus Ownable access control and reentrancy protection.
 */

// Minimal IERC721 interface (for clarity / external compatibility)
interface IERC721 {
    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);
    event Approval(address indexed owner, address indexed approved, uint256 indexed tokenId);
    event ApprovalForAll(address indexed owner, address indexed operator, bool approved);

    function balanceOf(address owner) external view returns (uint256);
    function ownerOf(uint256 tokenId) external view returns (address);
    function safeTransferFrom(address from, address to, uint256 tokenId, bytes calldata data) external;
    function safeTransferFrom(address from, address to, uint256 tokenId) external;
    function transferFrom(address from, address to, uint256 tokenId) external;
    function approve(address to, uint256 tokenId) external;
    function setApprovalForAll(address operator, bool approved) external;
    function getApproved(uint256 tokenId) external view returns (address);
    function isApprovedForAll(address owner, address operator) external view returns (bool);
}

interface IERC721Metadata is IERC721 {
    function name() external view returns (string memory);
    function symbol() external view returns (string memory);
    function tokenURI(uint256 tokenId) external view returns (string memory);
}

interface IERC721Receiver {
    function onERC721Received(address operator, address from, uint256 tokenId, bytes calldata data)
        external
        returns (bytes4);
}

contract MyNFT is IERC721Metadata {
    // ============ Custom Errors ============
    error MyNFT__SoldOut();
    error MyNFT__InsufficientPayment();
    error MyNFT__ZeroAddress();
    error MyNFT__WithdrawFailed();
    error MyNFT__InvalidQuantity();
    error MyNFT__ExceedsMaxPerTx();
    error MyNFT__NotOwnerOrApproved();
    error MyNFT__NotMinted();
    error MyNFT__NotOwner();
    error MyNFT__InvalidReceiver();
    error MyNFT__Reentrancy();

    // ============ Events (extra) ============
    event Minted(address indexed to, uint256 indexed tokenId, uint256 quantity);
    event BaseURIUpdated(string newBaseURI);
    event MintPriceUpdated(uint256 newPrice);
    event Withdrawn(address indexed to, uint256 amount);

    // ============ ERC721 Storage ============
    string private _name;
    string private _symbol;
    mapping(uint256 => address) private _owners;
    mapping(address => uint256) private _balances;
    mapping(uint256 => address) private _tokenApprovals;
    mapping(address => mapping(address => bool)) private _operatorApprovals;

    // ============ Collection Config ============
    uint256 public immutable MAX_SUPPLY;
    uint256 public mintPrice;
    uint256 public totalMinted;
    uint256 public maxPerTx = 10;
    string private _baseTokenURI;
    address public owner;

    // Reentrancy
    uint256 private _status;
    uint256 private constant _NOT_ENTERED = 1;
    uint256 private constant _ENTERED = 2;

    // ============ Modifiers ============
    modifier onlyOwner() {
        if (msg.sender != owner) revert MyNFT__NotOwner();
        _;
    }

    modifier nonReentrant() {
        if (_status == _ENTERED) revert MyNFT__Reentrancy();
        _status = _ENTERED;
        _;
        _status = _NOT_ENTERED;
    }

    // ============ Constructor ============
    constructor(
        string memory name_,
        string memory symbol_,
        uint256 maxSupply_,
        uint256 mintPrice_,
        string memory baseURI_
    ) {
        if (maxSupply_ == 0) revert MyNFT__InvalidQuantity();
        _name = name_;
        _symbol = symbol_;
        MAX_SUPPLY = maxSupply_;
        mintPrice = mintPrice_;
        _baseTokenURI = baseURI_;
        owner = msg.sender;
        _status = _NOT_ENTERED;
    }

    // ============ ERC721 Metadata ============
    function name() public view override returns (string memory) {
        return _name;
    }

    function symbol() public view override returns (string memory) {
        return _symbol;
    }

    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        if (_owners[tokenId] == address(0)) revert MyNFT__NotMinted();
        string memory base = _baseTokenURI;
        if (bytes(base).length == 0) return "";
        return string(abi.encodePacked(base, _toString(tokenId), ".json"));
    }

    // ============ ERC721 Core ============
    function balanceOf(address owner_) public view override returns (uint256) {
        if (owner_ == address(0)) revert MyNFT__ZeroAddress();
        return _balances[owner_];
    }

    function ownerOf(uint256 tokenId) public view override returns (address) {
        address o = _owners[tokenId];
        if (o == address(0)) revert MyNFT__NotMinted();
        return o;
    }

    function approve(address to, uint256 tokenId) public override {
        address o = ownerOf(tokenId);
        if (to == o) revert MyNFT__ZeroAddress();
        if (msg.sender != o && !isApprovedForAll(o, msg.sender)) {
            revert MyNFT__NotOwnerOrApproved();
        }
        _tokenApprovals[tokenId] = to;
        emit Approval(o, to, tokenId);
    }

    function getApproved(uint256 tokenId) public view override returns (address) {
        if (_owners[tokenId] == address(0)) revert MyNFT__NotMinted();
        return _tokenApprovals[tokenId];
    }

    function setApprovalForAll(address operator, bool approved) public override {
        if (operator == msg.sender) revert MyNFT__ZeroAddress();
        _operatorApprovals[msg.sender][operator] = approved;
        emit ApprovalForAll(msg.sender, operator, approved);
    }

    function isApprovedForAll(address owner_, address operator) public view override returns (bool) {
        return _operatorApprovals[owner_][operator];
    }

    function transferFrom(address from, address to, uint256 tokenId) public override {
        if (!_isApprovedOrOwner(msg.sender, tokenId)) revert MyNFT__NotOwnerOrApproved();
        _transfer(from, to, tokenId);
    }

    function safeTransferFrom(address from, address to, uint256 tokenId) public override {
        if (!_isApprovedOrOwner(msg.sender, tokenId)) revert MyNFT__NotOwnerOrApproved();
        _transfer(from, to, tokenId);
        if (!_checkOnERC721Received(from, to, tokenId, "")) {
            revert MyNFT__InvalidReceiver();
        }
    }

    function safeTransferFrom(address from, address to, uint256 tokenId, bytes calldata data) public override {
        if (!_isApprovedOrOwner(msg.sender, tokenId)) revert MyNFT__NotOwnerOrApproved();
        _transfer(from, to, tokenId);
        if (!_checkOnERC721Received(from, to, tokenId, data)) {
            revert MyNFT__InvalidReceiver();
        }
    }

    // ============ Minting ============
    function mint(uint256 quantity) external payable nonReentrant {
        if (quantity == 0 || quantity > maxPerTx) revert MyNFT__ExceedsMaxPerTx();
        if (totalMinted + quantity > MAX_SUPPLY) revert MyNFT__SoldOut();
        if (msg.value < mintPrice * quantity) revert MyNFT__InsufficientPayment();

        uint256 startId = totalMinted;
        totalMinted += quantity;

        for (uint256 i = 0; i < quantity; ) {
            _safeMint(msg.sender, startId + i);
            unchecked { ++i; }
        }
        emit Minted(msg.sender, startId, quantity);
    }

    function ownerMint(address to, uint256 quantity) external onlyOwner {
        if (to == address(0)) revert MyNFT__ZeroAddress();
        if (quantity == 0) revert MyNFT__InvalidQuantity();
        if (totalMinted + quantity > MAX_SUPPLY) revert MyNFT__SoldOut();

        uint256 startId = totalMinted;
        totalMinted += quantity;

        for (uint256 i = 0; i < quantity; ) {
            _safeMint(to, startId + i);
            unchecked { ++i; }
        }
        emit Minted(to, startId, quantity);
    }

    // ============ Admin ============
    function setBaseURI(string calldata newBaseURI) external onlyOwner {
        _baseTokenURI = newBaseURI;
        emit BaseURIUpdated(newBaseURI);
    }

    function setMintPrice(uint256 newPrice) external onlyOwner {
        mintPrice = newPrice;
        emit MintPriceUpdated(newPrice);
    }

    function setMaxPerTx(uint256 newMax) external onlyOwner {
        maxPerTx = newMax;
    }

    function withdraw() external onlyOwner nonReentrant {
        uint256 balance = address(this).balance;
        if (balance == 0) revert MyNFT__WithdrawFailed();
        (bool success, ) = owner.call{value: balance}("");
        if (!success) revert MyNFT__WithdrawFailed();
        emit Withdrawn(owner, balance);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert MyNFT__ZeroAddress();
        owner = newOwner;
    }

    // ============ Views ============
    function remainingSupply() external view returns (uint256) {
        return MAX_SUPPLY - totalMinted;
    }

    function exists(uint256 tokenId) external view returns (bool) {
        return _owners[tokenId] != address(0);
    }

    // ============ Internal ============
    function _safeMint(address to, uint256 tokenId) internal {
        if (to == address(0)) revert MyNFT__ZeroAddress();
        if (_owners[tokenId] != address(0)) revert MyNFT__NotMinted(); // already exists

        _balances[to] += 1;
        _owners[tokenId] = to;
        emit Transfer(address(0), to, tokenId);

        if (!_checkOnERC721Received(address(0), to, tokenId, "")) {
            revert MyNFT__InvalidReceiver();
        }
    }

    function _transfer(address from, address to, uint256 tokenId) internal {
        if (ownerOf(tokenId) != from) revert MyNFT__NotOwnerOrApproved();
        if (to == address(0)) revert MyNFT__ZeroAddress();

        delete _tokenApprovals[tokenId];
        _balances[from] -= 1;
        _balances[to] += 1;
        _owners[tokenId] = to;
        emit Transfer(from, to, tokenId);
    }

    function _isApprovedOrOwner(address spender, uint256 tokenId) internal view returns (bool) {
        address o = ownerOf(tokenId);
        return (spender == o || getApproved(tokenId) == spender || isApprovedForAll(o, spender));
    }

    function _checkOnERC721Received(address from, address to, uint256 tokenId, bytes memory data)
        private
        returns (bool)
    {
        if (to.code.length == 0) return true;
        try IERC721Receiver(to).onERC721Received(msg.sender, from, tokenId, data) returns (bytes4 retval) {
            return retval == IERC721Receiver.onERC721Received.selector;
        } catch {
            return false;
        }
    }

    function _toString(uint256 value) internal pure returns (string memory) {
        if (value == 0) return "0";
        uint256 temp = value;
        uint256 digits;
        while (temp != 0) {
            digits++;
            temp /= 10;
        }
        bytes memory buffer = new bytes(digits);
        while (value != 0) {
            digits -= 1;
            buffer[digits] = bytes1(uint8(48 + uint256(value % 10)));
            value /= 10;
        }
        return string(buffer);
    }

    receive() external payable {}
}
