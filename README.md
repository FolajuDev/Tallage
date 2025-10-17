# Tallage - Music Royalty NFT Distribution System

A decentralized protocol for tokenizing music rights and automatically distributing streaming revenue to NFT holders on the Stacks blockchain.

## Overview

Tallage revolutionizes music royalty distribution by enabling artists to tokenize their tracks as NFTs and automatically share streaming revenue with token holders. Built on Stacks, it provides transparent, trustless, and efficient royalty payments while maintaining full SIP-009 NFT standard compliance.

## Key Features

### For Artists
- **Tokenize Music Rights**: Create tracks and mint NFTs representing fractional ownership
- **Automated Revenue Distribution**: Deposit streaming royalties that automatically distribute to all NFT holders
- **Artist Verification System**: Build trust through platform-verified artist status
- **Multi-Track Support**: Manage multiple tracks with independent royalty pools
- **Track Deactivation**: Pause new mints while preserving existing royalty distributions

### For NFT Holders
- **Passive Income**: Earn proportional streaming royalties automatically
- **Claim Anytime**: Withdraw accumulated royalties on your schedule
- **Transferable Assets**: Trade or sell NFTs on secondary markets
- **Transparent Tracking**: View all royalty deposits and claims on-chain
- **Batch Operations**: Claim royalties from multiple NFTs in a single transaction

### Technical Features
- **SIP-009 Compliant**: Full implementation of Stacks NFT standard
- **Gas Optimized**: Batch minting and claiming for efficiency
- **Secure Architecture**: Emergency pause, re-entrancy protection, comprehensive validation
- **Marketplace Ready**: Operator approval system for seamless marketplace integration
- **Immutable Metadata**: Optional metadata freezing for permanence

## How It Works

### 1. Artist Onboarding
Artists get verified by the platform administrator to ensure authenticity and prevent fraud.

### 2. Track Creation
Verified artists create tracks with:
- Track name and metadata
- Total supply of NFTs (determines fractional ownership)
- Unique track ID for royalty pool management

### 3. NFT Minting
Artists mint royalty NFTs to distribute to:
- Fans who purchase them
- Investors seeking music rights
- Early supporters and community members
- Collaborative partners

### 4. Revenue Deposits
Streaming platforms or artists deposit royalties:
- Platform takes 2.5% fee for sustainability
- Remaining 97.5% divided equally among all minted NFTs
- Each deposit accumulates to the track's royalty pool

### 5. Royalty Claims
NFT holders claim their share:
- Proportional to their ownership stake
- Accumulated since last claim
- Automatic calculation prevents double-claiming
- Gas-efficient batch claiming available

## Economic Model

### Platform Fee Structure
- **Platform Fee**: 2.5% of all deposits
- **Artist Revenue**: 97.5% distributed to NFT holders
- **Minimum Deposit**: 0.001 STX to prevent spam

### Distribution Mechanism
Royalties are distributed using an accumulator pattern:
- Each deposit calculates per-token royalty amount
- Track maintains cumulative royalty-per-token value
- Individual NFTs track last claimed position
- Claimable amount = current accumulated - last claimed

### Example Scenario
```
Track: "Summer Vibes"
Total Supply: 100 NFTs
Minted: 100 NFTs
Deposit: 1000 STX

Platform Fee: 25 STX (2.5%)
Net Distribution: 975 STX (97.5%)
Per NFT: 9.75 STX

Each NFT holder can claim 9.75 STX
```

## Core Functions

### Track Management

**`create-track`**
```clarity
(create-track (name (string-utf8 100)) (total-supply uint))
```
Creates a new track with specified NFT supply. Caller must be verified artist.

**`deactivate-track`**
```clarity
(deactivate-track (track-id uint))
```
Stops new mints for a track. Existing NFTs continue receiving royalties.

### NFT Operations

**`mint-royalty-nft`**
```clarity
(mint-royalty-nft (track-id uint) (recipient principal) (token-uri (string-ascii 256)))
```
Mints a single royalty NFT for the specified track.

**`batch-mint-royalty-nfts`**
```clarity
(batch-mint-royalty-nfts (track-id uint) (recipients (list 50 principal)) (base-uri (string-ascii 256)))
```
Gas-efficient batch minting for up to 50 recipients.

**`transfer`**
```clarity
(transfer (token-id uint) (sender principal) (recipient principal))
```
Transfers NFT ownership. Automatically claims pending royalties before transfer.

### Royalty Distribution

**`deposit-royalties`**
```clarity
(deposit-royalties (track-id uint) (amount uint))
```
Deposits streaming revenue for a track. Automatically deducts platform fee and distributes to NFT holders.

**`claim-royalties`**
```clarity
(claim-royalties (token-id uint))
```
Claims accumulated royalties for a single NFT.

**`batch-claim-royalties`**
```clarity
(batch-claim-royalties (token-ids (list 50 uint)))
```
Claims royalties for multiple NFTs in one transaction.

### Query Functions

**`get-claimable-royalties`**
```clarity
(get-claimable-royalties (token-id uint))
```
Returns the amount of STX available to claim for a specific NFT.

**`get-track-info`**
```clarity
(get-track-info (track-id uint))
```
Returns complete track information including royalty statistics.

**`get-track-statistics`**
```clarity
(get-track-statistics (track-id uint))
```
Returns detailed statistics: supply, minted count, pool size, total distributed.

**`get-token-info`**
```clarity
(get-token-info (token-id uint))
```
Returns NFT metadata including track ID and token URI.

### Administrative Functions

**`verify-artist`**
```clarity
(verify-artist (artist principal))
```
Grants artist verification status. Contract owner only.

**`revoke-artist-verification`**
```clarity
(revoke-artist-verification (artist principal))
```
Removes artist verification. Contract owner only.

**`pause-contract`**
```clarity
(pause-contract)
```
Emergency pause for all state-changing operations. Contract owner only.

**`unpause-contract`**
```clarity
(unpause-contract)
```
Resumes normal operations. Contract owner only.

**`update-platform-treasury`**
```clarity
(update-platform-treasury (new-treasury principal))
```
Updates the address receiving platform fees. Contract owner only.

## Security Features

### Access Control
- Artist verification required for track creation
- Owner-only access for administrative functions
- Operator approval system for marketplace integration
- Comprehensive authorization checks on all operations

### Safety Mechanisms
- Emergency pause functionality
- Re-entrancy protection via claim-before-transfer
- Metadata freezing for immutability
- Maximum supply enforcement
- Minimum deposit requirements

### Input Validation
- Non-zero amount checks
- Valid recipient verification
- Track existence validation
- Token ownership confirmation
- Percentage bounds checking

## Event Emissions

All significant actions emit events for transparency and off-chain tracking:

- `mint`: New NFT creation
- `transfer`: NFT ownership changes
- `track-created`: New track initialization
- `track-deactivated`: Track minting stopped
- `royalties-deposited`: Revenue deposits
- `royalties-claimed`: Royalty withdrawals
- `artist-verified`: Artist status changes
- `contract-paused/unpaused`: State changes
- `metadata-updated/frozen`: Metadata changes

## Integration Guide

### For Marketplaces

1. Use `set-approval-for-all` to enable marketplace transfers
2. Call `is-approved-for-all` to verify operator permissions
3. Execute `transfer` on behalf of sellers
4. Query `get-owner` and `get-token-uri` for listings

### For Streaming Platforms

1. Authenticate artist and track ownership
2. Calculate royalty amounts from streaming data
3. Call `deposit-royalties` with track ID and amount
4. Monitor deposit events for confirmation
5. Provide users with transaction receipts

### For Wallet Integration

1. Display owned NFTs via `get-owner` queries
2. Show claimable amounts with `get-claimable-royalties`
3. Enable one-click claiming with `claim-royalties`
4. Support batch operations for multiple NFTs
5. Display track information and royalty history

## Gas Optimization Strategies

### Batch Operations
Use batch functions when handling multiple items:
- `batch-mint-royalty-nfts`: Mint up to 50 NFTs at once
- `batch-claim-royalties`: Claim from up to 50 NFTs simultaneously

### Claim Timing
- Claims are cumulative - no deadline pressure
- Batch multiple claims to save on transaction fees
- Automatic claim on transfer optimizes gas usage

### Efficient Storage
- Accumulator pattern minimizes storage updates
- Per-track royalty tracking reduces per-NFT storage
- Single map lookups for most operations

## Use Cases

### Direct-to-Fan Music Financing
Artists pre-sell royalty rights to fund album production. Early supporters become long-term stakeholders.

### Music Investment Platform
Platforms enable fractional music rights investment, democratizing access to music royalty streams.

### Fan Engagement
Artists reward loyal fans with royalty NFTs as exclusive benefits, creating aligned incentives.

### Collaborative Splits
Artists automatically split royalties with producers, featured artists, and collaborators via NFT distribution.

### Music Catalog Tokenization
Established artists tokenize back catalogs, providing liquidity while maintaining streaming relationships.

## Smart Contract Architecture

### Modular Design
- **NFT Core**: SIP-009 implementation with extensions
- **Royalty Engine**: Accumulator-based distribution system
- **Track Management**: Multi-track support with independent pools
- **Access Control**: Artist verification and operator approvals
- **Admin Functions**: Emergency controls and configuration

### Data Structures

**Tracks**: Artist info, supply, royalty pool, statistics  
**NFT Ownership**: Token ID to owner mapping  
**Token Metadata**: Track association, URI, freeze status  
**Royalty Tracking**: Per-track accumulator, per-NFT claims  
**Verified Artists**: Artist authentication status  
**Operator Approvals**: Marketplace permission system

### Design Patterns

**Accumulator Pattern**: Efficient O(1) royalty distribution  
**Claim-Based Withdrawal**: Gas-efficient, user-controlled claiming  
**Check-Effects-Interactions**: Security pattern for external calls  
**Emergency Stop**: Circuit breaker for security incidents  
**Access Control Lists**: Role-based permission system

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR_UNAUTHORIZED | Caller lacks required permissions |
| 101 | ERR_NOT_FOUND | Token or track doesn't exist |
| 102 | ERR_ALREADY_EXISTS | Duplicate resource creation |
| 103 | ERR_INVALID_AMOUNT | Zero or negative amount |
| 104 | ERR_INSUFFICIENT_BALANCE | Not enough balance for operation |
| 105 | ERR_PAUSED | Contract in emergency pause |
| 106 | ERR_INVALID_RECIPIENT | Invalid recipient address |
| 107 | ERR_NO_CLAIMABLE_ROYALTIES | No royalties to claim |
| 108 | ERR_INVALID_PERCENTAGE | Percentage out of bounds |
| 109 | ERR_TRANSFER_FAILED | STX transfer failed |
| 110 | ERR_METADATA_FROZEN | Metadata permanently frozen |
| 111 | ERR_MAX_SUPPLY_REACHED | All NFTs already minted |
| 112 | ERR_INVALID_TRACK | Track not found or inactive |

## Testing Strategy

### Unit Tests
- Individual function validation
- Error handling verification
- Access control checks
- Edge case coverage

### Integration Tests
- End-to-end workflows
- Multi-user scenarios
- Batch operation validation
- State consistency checks

### Security Tests
- Re-entrancy attack prevention
- Authorization bypass attempts
- Overflow/underflow checks
- Emergency pause functionality

### Performance Tests
- Gas usage optimization
- Batch operation limits
- Large-scale distribution
- Query performance

## Deployment Checklist

1. Deploy contract to Stacks testnet
2. Verify contract source code
3. Test all core functions
4. Verify artist and create test tracks
5. Mint test NFTs and verify distribution
6. Test emergency pause mechanism
7. Audit platform fee calculations
8. Verify event emissions
9. Test marketplace integration
10. Deploy to mainnet with ceremony

## Future Enhancements

### Planned Features
- Multi-currency support (SIP-010 tokens)
- Governance token for platform decisions
- Automated royalty splitting for collaborations
- NFT staking for bonus rewards
- Time-locked royalty streaming
- Secondary market royalty fees
- Analytics dashboard integration

### Potential Integrations
- Major streaming platform APIs
- Decentralized storage (IPFS, Arweave)
- Cross-chain bridges for multi-chain NFTs
- DeFi protocols for royalty-backed loans
- Social platforms for artist promotion
