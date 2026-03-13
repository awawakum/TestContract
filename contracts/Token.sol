pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
  // ------------------------------------------ //
  // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
  // ------------------------------------------ //
  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  // ------------------------------------------ //
  // ----- END: DO NOT EDIT THIS SECTION ------ //  
  // ------------------------------------------ //

  // ─── События ERC-20 ───────────────────────────────────────────────────────
  event Transfer(address indexed from, address indexed to, uint256 value);
  event Approval(address indexed owner, address indexed spender, uint256 value);

  // ERC20
  mapping(address => mapping(address => uint256)) private _allowances;

  // Holder tracking
  address[] private _holders;
  mapping(address => uint256) private _holderIndex;

  // Dividends
  mapping(address => uint256) private _withdrawableDividend;

  constructor() {
    _holders.push(address(0)); // sentinel at index 0
  }

  // ─── IERC20 ───────────────────────────────────────────────────────────────

  function allowance(address owner, address spender) external view override returns (uint256) {
    return _allowances[owner][spender];
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    require(spender != address(0), "Token: approve to zero address");
    _allowances[msg.sender][spender] = value;
    emit Approval(msg.sender, spender, value);
    return true;
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    require(to != address(0), "Token: transfer to zero address");
    _transfer(msg.sender, to, value);
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    require(to != address(0), "Token: transfer to zero address");
    // sub() reverts with message if allowance is exceeded — no separate require needed
    _allowances[from][msg.sender] = _allowances[from][msg.sender].sub(value, "Token: allowance exceeded");
    _transfer(from, to, value);
    return true;
  }

  // ─── IMintableToken ───────────────────────────────────────────────────────

  function mint() external payable override {
    require(msg.value > 0, "Token: send ETH to mint");
    balanceOf[msg.sender] = balanceOf[msg.sender].add(msg.value);
    totalSupply = totalSupply.add(msg.value);
    _addHolder(msg.sender);
    emit Transfer(address(0), msg.sender, msg.value); // mint: from zero address
  }

  function burn(address payable dest) external override {
    require(dest != address(0), "Token: burn to zero address");
    uint256 amount = balanceOf[msg.sender];
    require(amount > 0, "Token: nothing to burn");
    balanceOf[msg.sender] = 0;
    totalSupply = totalSupply.sub(amount);
    _removeHolder(msg.sender);
    emit Transfer(msg.sender, address(0), amount); // burn: to zero address
    (bool ok, ) = dest.call{value: amount}("");
    require(ok, "Token: ETH transfer failed");
  }

  // ─── IDividends ───────────────────────────────────────────────────────────

  function getNumTokenHolders() external view override returns (uint256) {
    return _holders.length - 1;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    if (index == 0 || index >= _holders.length) return address(0);
    return _holders[index];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "Token: send ETH to distribute");
    require(totalSupply > 0, "Token: no holders");
    uint256 supply = totalSupply;
    uint256 total = msg.value;
    for (uint256 i = 1; i < _holders.length; i++) {
      address holder = _holders[i];
      uint256 bal = balanceOf[holder];
      if (bal == 0) continue;
      uint256 share = total.mul(bal).div(supply);
      _withdrawableDividend[holder] = _withdrawableDividend[holder].add(share);
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return _withdrawableDividend[payee];
  }

  function withdrawDividend(address payable dest) external override {
    require(dest != address(0), "Token: withdraw to zero address");
    uint256 amount = _withdrawableDividend[msg.sender];
    require(amount > 0, "Token: no dividend");
    _withdrawableDividend[msg.sender] = 0;
    (bool ok, ) = dest.call{value: amount}("");
    require(ok, "Token: ETH transfer failed");
  }

  // ─── Internal ─────────────────────────────────────────────────────────────

  function _transfer(address from, address to, uint256 value) internal {
    // sub() reverts with message if balance is insufficient — no separate require needed
    balanceOf[from] = balanceOf[from].sub(value, "Token: insufficient balance");
    balanceOf[to] = balanceOf[to].add(value);
    if (balanceOf[from] == 0) _removeHolder(from);
    if (value > 0) _addHolder(to);
    emit Transfer(from, to, value);
  }

  function _addHolder(address account) internal {
    if (_holderIndex[account] == 0) {
      _holders.push(account);
      _holderIndex[account] = _holders.length - 1;
    }
  }

  function _removeHolder(address account) internal {
    uint256 idx = _holderIndex[account];
    if (idx == 0) return;
    uint256 lastIdx = _holders.length - 1;
    if (idx != lastIdx) {
      address last = _holders[lastIdx];
      _holders[idx] = last;
      _holderIndex[last] = idx;
    }
    _holders.pop();
    _holderIndex[account] = 0;
  }
}
