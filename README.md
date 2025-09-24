# Stellar Constellation Forge

A decentralized crowdfunding smart contract built on the Stacks blockchain using Clarity. This contract enables users to create funding campaigns (constellations) with specific goals and deadlines, allowing contributors to channel energy (STX tokens) toward projects they believe in.

## Overview

The Stellar Constellation Forge transforms traditional crowdfunding into a cosmic-themed venture platform where:
- **Navigators** create funding constellations with specific energy targets
- **Contributors** channel energy (STX tokens) to support promising ventures
- **Constellations** either reach their luminous state (funded) or expire
- **Energy** can be harvested by successful navigators or reclaimed by contributors

## Key Features

- **Decentralized Funding**: No intermediaries - direct peer-to-peer funding
- **All-or-Nothing Model**: Funds are only released when targets are met
- **Automatic Refunds**: Contributors get refunds if campaigns fail
- **Transparent Tracking**: All contributions and campaign details are publicly visible
- **Time-Bound Campaigns**: Built-in expiration mechanism prevents indefinite campaigns

## Contract Functions

### Public Functions

#### `forge-constellation`
Creates a new funding constellation.
```clarity
(forge-constellation beacon-name mission-brief target-magnitude expiration-cycle)
