# Alliance Gate — EVE Frontier Hackathon 2026

> **Rebuild civilization through cooperation.** Alliance Gate is a Smart Gate extension that lets gate owners form multi-tribe alliances, enabling only allied factions to pass through their gates. Diplomacy meets infrastructure.

---

## What It Does

In EVE Frontier, Smart Gates control who can travel between star systems. The default behavior is open — anyone can jump. With extensions, gate owners can enforce custom rules.

**Alliance Gate** replaces the default single-tribe restriction with a **multi-tribe alliance system**:

- Gate owners configure an **alliance** of multiple tribes
- Only characters from allied tribes receive jump permits
- Alliances can be **dynamically updated** — add or remove tribes in real-time
- An on-chain **activity counter** tracks total permits issued
- Configurable **permit expiry** duration

This creates emergent gameplay around **diplomacy, trade agreements, and territorial control** — the building blocks of civilization.

---

## Architecture

```
┌─────────────────────────────────────────────────┐
│                  Move Contracts                  │
├─────────────────────────────────────────────────┤
│  config.move          → Shared ExtensionConfig  │
│                         AdminCap, XAuth witness │
│  alliance_permit.move → Multi-tribe alliance    │
│                         gate logic (NEW)        │
│  tribe_permit.move    → Single-tribe gate logic │
│  corpse_gate_bounty.move → Bounty + gate combo  │
└──────────────────────┬──────────────────────────┘
                       │
                       ▼
┌─────────────────────────────────────────────────┐
│              TypeScript Scripts                  │
├─────────────────────────────────────────────────┤
│  configure-alliance.ts   → Set alliance tribes  │
│  issue-alliance-permit.ts → Issue jump permit   │
│  manage-alliance.ts      → Add/remove tribes    │
│  jump-with-permit.ts     → Execute the jump     │
└─────────────────────────────────────────────────┘
```

### Key Contract: `alliance_permit.move`

The core module stores an `AllianceConfig` as a dynamic field on the shared `ExtensionConfig`:

```move
public struct AllianceConfig has drop, store {
    allied_tribes: vector<u32>,      // Allowed tribe IDs
    expiry_duration_ms: u64,         // Permit lifetime
    total_permits_issued: u64,       // Activity counter
}
```

When a character requests passage:
1. Their tribe is checked against `allied_tribes`
2. If allied → a time-limited `JumpPermit` is issued via the world gate API
3. The `total_permits_issued` counter increments
4. If not allied → transaction aborts with `ENotAlliedTribe`

---

## Quick Start

### Prerequisites

- [Git](https://git-scm.com/book/en/v2/Getting-Started-Installing-Git)
- [Docker](https://docs.docker.com/get-docker/)

### Setup

```bash
# Clone and enter the project
git clone <this-repo>
cd builder-scaffold

# Start the dev container (includes Sui CLI + Node.js)
cd docker
docker compose run --rm --service-ports sui-dev
```

Inside the container:

```bash
# Clone world contracts
cd /workspace
git clone -b v0.0.18 https://github.com/evefrontier/world-contracts.git

# Generate keys and deploy world
/workspace/builder-scaffold/docker/scripts/generate-world-env.sh
cd world-contracts
pnpm install && pnpm deploy-world localnet && pnpm configure-world localnet && pnpm create-test-resources localnet

# Copy artifacts to builder-scaffold
NETWORK=localnet
mkdir -p /workspace/builder-scaffold/deployments/$NETWORK/
cp -r deployments/* /workspace/builder-scaffold/deployments/
cp test-resources.json /workspace/builder-scaffold/test-resources.json
cp contracts/world/Pub.localnet.toml /workspace/builder-scaffold/deployments/localnet/Pub.localnet.toml

# Publish the alliance gate contract
cd /workspace/builder-scaffold/move-contracts/smart_gate_extension
sui client test-publish --build-env testnet --pubfile-path ../../deployments/localnet/Pub.localnet.toml

# Note the BUILDER_PACKAGE_ID and EXTENSION_CONFIG_ID from output
# Set them in /workspace/builder-scaffold/.env (see .env.example)

cd /workspace/builder-scaffold
pnpm install
```

### Demo Flow

```bash
# 1. Configure alliance with tribes [100, 200, 300]
pnpm configure-alliance

# 2. Authorize the extension on both gates
pnpm authorise-gate-extension

# 3. Issue an alliance jump permit
pnpm issue-alliance-jump-permit

# 4. Jump through the gate!
pnpm jump-with-permit

# 5. Dynamically add a new tribe to the alliance
npx tsx ts-scripts/smart_gate_extension/manage-alliance.ts add 400

# 6. Remove a tribe from the alliance
npx tsx ts-scripts/smart_gate_extension/manage-alliance.ts remove 200
```

---

## File Structure

```
move-contracts/smart_gate_extension/
├── Move.toml
└── sources/
    ├── config.move              # Shared config + AdminCap + XAuth witness
    ├── alliance_permit.move     # ★ Multi-tribe alliance gate (new)
    ├── tribe_permit.move        # Single-tribe gate (base example)
    └── corpse_gate_bounty.move  # Bounty gate (base example)

ts-scripts/smart_gate_extension/
├── configure-alliance.ts        # ★ Set up alliance tribes
├── issue-alliance-jump-permit.ts # ★ Issue alliance permit
├── manage-alliance.ts           # ★ Add/remove tribes
├── authorise-gate-extension.ts  # Authorize extension on gates
├── jump-with-permit.ts          # Execute jump with permit
├── configure-rules.ts           # Configure tribe/bounty rules
├── issue-tribe-jump-permit.ts   # Issue single-tribe permit
├── collect-corpse-bounty.ts     # Collect bounty for gate access
├── modules.ts                   # Module name constants
└── extension-ids.ts             # Env/on-chain ID resolution
```

Files marked with ★ are new code created for this hackathon submission.

---

## How It Ties to "Rebuild Civilization"

In a galaxy where civilization has collapsed, rebuilding requires **cooperation between factions**. Alliance Gate creates the infrastructure for this:

- **Trade corridors**: Allied tribes can establish safe trade routes through shared gate networks
- **Defensive perimeters**: Lock gates to only allied tribes, creating territorial boundaries
- **Dynamic diplomacy**: Add tribes to the alliance to form new partnerships, or remove them when trust breaks down
- **Measurable activity**: On-chain permit counter shows how active a trade route is
- **Decentralized governance**: Gate owners independently decide which tribes to ally with — no central authority

---

## Tech Stack

| Layer | Technology |
|---|---|
| Smart contracts | Move (Sui) |
| Blockchain | Sui (localnet / testnet) |
| Scripts & tooling | TypeScript, pnpm |
| Dev environment | Docker |
| Framework | EVE Frontier builder-scaffold |

---

## What's Original

This submission extends the official builder-scaffold with:

1. **`alliance_permit.move`** — A new Move module implementing multi-tribe alliance logic with dynamic membership and activity tracking
2. **`configure-alliance.ts`** — Script to initialize an alliance with multiple tribes
3. **`issue-alliance-jump-permit.ts`** — Script to issue permits through the alliance system
4. **`manage-alliance.ts`** — Script for dynamic tribe management (add/remove)

The base scaffold (config, tribe_permit, corpse_gate_bounty, and all utility code) is from the official [evefrontier/builder-scaffold](https://github.com/evefrontier/builder-scaffold) repository.

---

## Original Builder Scaffold

This project is built on top of the [EVE Frontier Builder Scaffold](https://github.com/evefrontier/builder-scaffold). For the full scaffold documentation, see:

| Area | Purpose |
|------|---------|
| [docker/](./docker/readme.md) | Dev container (Sui CLI + Node.js) — used by the Docker flow. |
| [move-contracts/](./move-contracts/readme.md) | Custom Smart Assembly examples; build & publish. |
| [ts-scripts/](./ts-scripts/readme.md) | TypeScript scripts to call your contracts. |
| [setup-world/](./setup-world/readme.md) | What "deploy world" does and what gets created. |
| [dapps/](./dapps/readme.md) | Reference dApp template (optional). |
| [zklogin/](./zklogin/readme.md) | zkLogin CLI for OAuth-based signing (optional). |

---

## License

MIT

- [Git](https://git-scm.com/book/en/v2/Getting-Started-Installing-Git)
- [Docker](https://docs.docker.com/get-docker/) (for Docker path) **or** [Sui CLI](https://docs.sui.io/guides/developer/getting-started) + Node.js (for Host path)

## Quickstart

**1. Clone the repo**:

```bash
mkdir -p workspace && cd workspace
git clone https://github.com/evefrontier/builder-scaffold.git
cd builder-scaffold
```

**2. Follow one flow** (world deploy → build custom contract → interact):

| Path | When to use |
|------|--------------|
| **[Docker](./docs/builder-flow-docker.md)** | No Sui/Node on host; run everything in a container (local or testnet). Recommended for local testing  |
| **[Host](./docs/builder-flow-host.md)** | Sui CLI + Node.js on your machine; target local or testnet. |
| **[Building on an existing world](./docs/building-on-existing-world.md)** | World already deployed (e.g. shared server, live game); you don't deploy the world yourself. *(WIP – guide coming soon; use Docker/Host flows for now.)* |

By the end you’ll have a deployed world (or use an existing one), a published custom contract (e.g. `smart_gate_extension`), and scripts that call it.

## What's in this repo

| Area | Purpose |
|------|---------|
| [docker/](./docker/readme.md) | Dev container (Sui CLI + Node.js) — used by the Docker flow. |
| [move-contracts/](./move-contracts/readme.md) | Custom Smart Assembly examples (e.g. [smart_gate_extension](./move-contracts/smart_gate_extension/)); build & publish. |
| [ts-scripts/](./ts-scripts/readme.md) | TypeScript scripts to call your contracts; run after publishing. |
| [setup-world/](./setup-world/readme.md) | What “deploy world” does and what gets created (world flow steps are in the flow guides). |
| [dapps/](./dapps/readme.md) | Reference dApp template (optional next step). |
| [zklogin/](./zklogin/readme.md) | zkLogin CLI for OAuth-based signing (optional). |

## Contributing

Contributions welcome! Please read [CONTRIBUTING.md](./CONTRIBUTING.md) and open an issue or feature request before submitting PRs.
