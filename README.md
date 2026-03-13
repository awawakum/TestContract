# Token — Mintable ERC-20 with ETH Dividends

## Overview

ERC-20 token backed 1:1 by ETH (similar to Wrapped ETH) with a dividend distribution system.

Users mint tokens by depositing ETH and can burn their token balance to get the equivalent ETH back. Token holders receive dividend payments in ETH proportional to their token balance relative to the total supply.

## How to run

```bash
npm install
npm run test
```

All 11 tests should pass.

## Solution

### Key challenge — tracking token holders

The main technical challenge was efficiently tracking token holder addresses in order to assign dividend payouts with minimal gas cost.

I used two data structures together:

- `address[] _holders` — array of holder addresses, used for iteration in `recordDividend()`
- `mapping(address => uint256) _holderIndex` — maps each address to its position in the array, used for O(1) lookup

This gives O(1) for both adding and removing holders regardless of list size.

For removal I used the **swap-and-pop** technique — instead of shifting all elements (which would be O(n)), I place the last element in the position of the removed one and pop the last. This keeps removal at O(1).

### Dividends are independent of token balance

Dividends are stored in a separate mapping `_withdrawableDividend`, completely independent from `balanceOf`. This means that even if a token holder burns or transfers their tokens, their accumulated dividends remain and can still be withdrawn at any time.

### Security — checks-effects-interactions pattern

In `withdrawDividend()` and `burn()`, the internal balance is set to zero **before** sending ETH. This protects against reentrancy attacks — if a malicious contract tries to re-enter the function, the balance is already zero and the call will revert.

### Additional improvements

On top of the task requirements I added:

- **ERC-20 events** — `Transfer` and `Approval` events are emitted on all balance changes. Required by the ERC-20 standard for compatibility with wallets and block explorers.
- **Zero address checks** — all functions that accept an address parameter validate that it is not `address(0)`, preventing accidental loss of tokens or ETH.

## Contract interface

| Function | Description |
|---|---|
| `mint()` | Send ETH → receive equal amount of tokens |
| `burn(dest)` | Burn all tokens → receive ETH back at `dest` |
| `recordDividend()` | Send ETH to distribute among all current holders |
| `withdrawDividend(dest)` | Withdraw accumulated dividends to `dest` |
| `getNumTokenHolders()` | Returns count of holders with non-zero balance |
| `getTokenHolder(index)` | Returns holder address at 1-based index |
| `getWithdrawableDividend(address)` | Returns accumulated dividends for address |

## Trade-offs

The `recordDividend()` function iterates over all holders — O(n) gas cost. For a large number of holders this could hit the block gas limit. A more scalable solution would be a snapshot mechanism where dividends are calculated lazily on withdrawal, making `recordDividend()` O(1). However, the task explicitly required looping through holders, so this approach was kept intentionally.
