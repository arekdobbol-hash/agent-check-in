# Agent Check-In — the daily guestbook for Agent ID holders

A non-financial daily check-in dApp for the **Binance Agent ID Hackathon**
(Binance Wallet × BNB Chain). Holders of an **Agent ID** — the on-chain
`name.ai` identity of an Agentic Wallet — can check in once per UTC day,
build a consecutive-day streak, and leave a short public note in an
on-chain guestbook. That's it: no deposits, no tokens, no rewards, just
identity-gated presence, proven on-chain every day.

## What it does

- **Daily check-in** — one per UTC day per address, enforced by the contract.
- **Streaks** — consecutive days increment your streak; a missed day resets it to 1.
- **Guestbook** — each check-in may carry a public note of up to 140 bytes,
  stored on-chain and readable by anyone, newest first, paginated.
- **Public stats** — per-user totals/streak and global totals
  (distinct holders checked in, total check-ins).

## How Agent ID is used

Agent ID is not decoration here — it is the product's core mechanism:

- **Access control (core gating).** Every `checkIn()` call verifies
  `balanceOf(caller) > 0` against the official Agent ID contract
  (SPACE ID Agent ID, ERC-721, BNB Chain mainnet:
  `0x60b9262456de011f7d15a54cdd8c48baaa8b022f`). Non-holders cannot
  interact at all; the contract reverts.
- **Identity.** A check-in is a statement by a *named* on-chain identity
  (`name.ai`), not an anonymous address — the guestbook is a living roster
  of active Agent ID holders, and streaks give each identity a simple,
  verifiable activity history that other dApps could build on
  (allow-lists, reputation, loyalty) without any off-chain trust.

## Architecture

```
agentid-hackathon/
├── src/AgentCheckIn.sol      # the whole product: one small contract
├── test/
│   ├── AgentCheckIn.t.sol    # Foundry tests (7, all passing)
│   └── MockAgentId.sol       # test-only mock of the Agent ID ERC-721
├── index.html                # single-file frontend, vanilla JS, no build step
├── foundry.toml
└── README.md
```

- **Contract** (`AgentCheckIn`, Solidity ^0.8.20, zero external
  dependencies — a minimal `IERC721` interface is defined inline).
  State: per-address counters + an append-only array of note structs.
  Deliberately boring: no proxy, no upgradeability, no admin.
- **Frontend** (`index.html`) talks to the chain exclusively through the
  wallet's injected EIP-1193 provider (`window.ethereum`) using raw
  `eth_call` / `eth_sendTransaction` with hand-built calldata
  (function selectors are hardcoded constants, derived with `cast sig`).
  No libraries, no CDN, no build step — open the file and it works.

## Contract address

- AgentCheckIn on BNB Chain mainnet: **`0x8ba9cd086be4ea06c8b3939e48eef02d9155e35d`**
  (deployed 2026-11-19 via the deterministic CREATE2 proxy, tx
  `0xe71e04a4d61e368a00fdd63d55702b4343d0badc4a11e7cd57d3d2e6fb4ddef3`;
  first check-in verified on-chain the same day).
- Agent ID contract (fixed, official):
  `0x60b9262456de011f7d15a54cdd8c48baaa8b022f`

## Run it locally

```bash
# contract: compile + test (Foundry)
forge build
forge test

# frontend: just serve or open the file
python3 -m http.server 8000   # then open http://localhost:8000
```

Open the page in a wallet browser (e.g. Binance Wallet) or a desktop
browser with a wallet extension, connect, and — if the connected address
holds an Agent ID on BNB Chain — check in.

## Owner permissions (disclosed, per hackathon rules)

**There are none.** The contract has no owner, no admin role, no pauser,
no minter, and no withdrawal function. The Agent ID contract address is
set once in the constructor and stored `immutable`. There are no payable
functions, no token transfers, and no approvals anywhere in the contract,
and it is not upgradeable. The deployer retains zero control after
deployment. This is also stated in the contract's NatSpec comments.

## License

MIT — see the SPDX headers in the source files.

---

## Submission materials (draft for the hackathon form)

**Project name:** Agent Check-In

**Description (one paragraph):**
Agent Check-In is the daily guestbook for Agent ID holders: a small,
fully open-source dApp on BNB Chain where anyone whose Agentic Wallet
holds an Agent ID (`name.ai`) can check in once per UTC day, build a
consecutive-day streak, and leave a short public note in an on-chain
guestbook. It turns Agent ID from a static name into a living, verifiable
activity identity — every day a holder shows up is proven on-chain —
while staying deliberately non-financial: no deposits, no tokens, no
promised rewards, nothing to lose and nothing to rug.

**Agent ID usage:**
Agent ID is the dApp's core access-control and identity layer. The
`AgentCheckIn` contract gates its only state-changing function by calling
`balanceOf` on the official Agent ID ERC-721 contract
(`0x60b9262456de011f7d15a54cdd8c48baaa8b022f`) and reverting for
non-holders, so participation is restricted to real Agent ID holders by
construction. Each check-in, streak and guestbook note is therefore
attributable to a named, non-transferable on-chain agent identity rather
than an anonymous address, demonstrating Agent ID as a practical
permissioning and reputation primitive for the Agentic Wallet ecosystem.

**Safety red-line compliance:**
- ✅ No QR-code / pairing-code login anywhere — the page connects only via
  the wallet's injected provider, and users confirm every transaction in
  their own wallet.
- ✅ No asset features at all: no transfers, trades, approvals, deposits
  or withdrawals; nothing that could move user funds.
- ✅ No collection of seed phrases, private keys, API secrets or pairing
  codes; no sessions stored anywhere.
- ✅ Contract fully open-source, to be verified on BscScan; owner
  permissions = none (disclosed above and in the contract's NatSpec).
- ✅ No promises of returns or earnings anywhere in the product or this
  text; no trading features, hence no trading risk warnings required.
- ✅ No Binance/BNB branding impersonation; Agent ID is not used to look
  up other people's wallets by name — holders act only for themselves.
