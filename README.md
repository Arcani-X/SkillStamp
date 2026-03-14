# SkillStamp

**Version:** 1.0.0

SkillStamp validates professional competencies through peer-attested on-chain credentials and micro-certifications on the Stacks blockchain. Issuers register to create skill definitions, issue credentials to recipients, and peers can add attestations to strengthen a credential's credibility. Once a credential reaches its attestation threshold, it is considered "verified."

---

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Architecture](#architecture)
- [Contract Functions](#contract-functions)
  - [Public Functions](#public-functions)
  - [Read-Only Functions](#read-only-functions)
- [Error Codes](#error-codes)
- [Installation](#installation)
- [Testing](#testing)
- [Deployment](#deployment)
- [Usage Examples](#usage-examples)
- [License](#license)

---

## Overview

SkillStamp introduces a decentralized credentialing system where professional skills are defined on-chain and validated through peer attestations. Unlike traditional certification models that rely on a single authority, SkillStamp enables a network of registered issuers to collectively vouch for a recipient's competency. Each skill defines an attestation threshold -- the minimum number of peer attestations required before a credential is considered verified.

### Key Concepts

- **Issuer**: A registered principal (individual or organization) authorized to create skills, issue credentials, and attest to others' competencies.
- **Skill**: A defined professional competency with a name, description, category, and attestation threshold.
- **Credential**: A record linking a recipient to a specific skill, tracking its status and the number of attestations received.
- **Attestation**: A peer endorsement from a registered issuer added to an existing credential.
- **Verification**: A credential is considered verified when its attestation count meets or exceeds the skill's attestation threshold.

---

## Features

- **Open Issuer Registration**: Any principal can register as an issuer to participate in the credentialing ecosystem.
- **Skill Creation**: Registered issuers define skills with customizable attestation thresholds.
- **Credential Issuance**: Issuers create credentials for recipients, automatically recording the first attestation.
- **Peer Attestation**: Multiple issuers can attest to a single credential, building trust through consensus.
- **Threshold-Based Verification**: Credentials are verified only after reaching the required number of attestations.
- **Recipient-Controlled Revocation**: Only credential recipients can revoke their own credentials.
- **Skill Deactivation**: Skill creators can deactivate skills to prevent new credentials from being issued.
- **Issuer Management**: The contract owner or the issuer themselves can deactivate issuer accounts.
- **Self-Attestation Prevention**: The contract prevents recipients from attesting to their own credentials.

---

## Architecture

### Data Maps

| Map | Key | Description |
|-----|-----|-------------|
| `issuers` | `principal` | Stores issuer registration details (name, registration block, active status) |
| `skills` | `uint (skill-id)` | Stores skill definitions (name, description, category, creator, threshold) |
| `credentials` | `uint (credential-id)` | Stores credential records (skill-id, recipient, status, attestation count) |
| `attestations` | `{credential-id, attester}` | Tracks individual attestation records |
| `recipient-skill-credential` | `{recipient, skill-id}` | Lookup map from recipient and skill to credential ID |
| `issuer-skill-count` | `principal` | Tracks the number of skills created by each issuer |
| `recipient-credential-count` | `principal` | Tracks the number of credentials held by each recipient |

### Status Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `STATUS-ACTIVE` | `u1` | Credential is active and valid |
| `STATUS-REVOKED` | `u2` | Credential has been revoked by the recipient |

---

## Contract Functions

### Public Functions

#### `register-issuer`

Registers the caller as a new issuer in the system.

| Parameter | Type | Description |
|-----------|------|-------------|
| `name` | `string-utf8 64` | Display name of the issuer |

**Returns:** `(ok true)` on success.

**Authorization:** Open to any principal. Fails if the caller is already registered.

---

#### `create-skill`

Creates a new skill definition in the system.

| Parameter | Type | Description |
|-----------|------|-------------|
| `name` | `string-utf8 64` | Name of the skill |
| `description` | `string-utf8 256` | Detailed description of the skill |
| `category` | `string-utf8 32` | Category for grouping related skills |
| `attestation-threshold` | `uint` | Minimum number of attestations required for verification |

**Returns:** `(ok uint)` -- the newly created skill ID.

**Authorization:** Caller must be a registered and active issuer.

---

#### `issue-credential`

Issues a new credential to a recipient for a specific skill. The issuer's attestation is automatically recorded as the first attestation.

| Parameter | Type | Description |
|-----------|------|-------------|
| `skill-id` | `uint` | ID of the skill to credential |
| `recipient` | `principal` | Address of the credential recipient |

**Returns:** `(ok uint)` -- the newly created credential ID.

**Authorization:** Caller must be a registered and active issuer. Cannot issue a credential to oneself. The skill must exist and be active. A recipient cannot hold duplicate credentials for the same skill.

---

#### `attest-credential`

Adds a peer attestation to an existing credential. Each issuer can only attest once per credential.

| Parameter | Type | Description |
|-----------|------|-------------|
| `credential-id` | `uint` | ID of the credential to attest |

**Returns:** `(ok true)` on success.

**Authorization:** Caller must be a registered and active issuer. Cannot attest to own credential. Credential must be active. Caller must not have already attested to this credential.

---

#### `revoke-credential`

Revokes an active credential. Only the credential recipient can perform this action.

| Parameter | Type | Description |
|-----------|------|-------------|
| `credential-id` | `uint` | ID of the credential to revoke |

**Returns:** `(ok true)` on success.

**Authorization:** Caller must be the credential recipient.

---

#### `deactivate-skill`

Deactivates a skill definition, preventing new credentials from being issued for it.

| Parameter | Type | Description |
|-----------|------|-------------|
| `skill-id` | `uint` | ID of the skill to deactivate |

**Returns:** `(ok true)` on success.

**Authorization:** Caller must be the skill creator.

---

#### `deactivate-issuer`

Deactivates an issuer account, preventing them from creating skills, issuing credentials, or attesting.

| Parameter | Type | Description |
|-----------|------|-------------|
| `issuer-address` | `principal` | Address of the issuer to deactivate |

**Returns:** `(ok true)` on success.

**Authorization:** Caller must be the contract owner or the issuer themselves.

---

### Read-Only Functions

#### `get-issuer`

Returns issuer details for a given principal.

| Parameter | Type | Description |
|-----------|------|-------------|
| `who` | `principal` | Address to look up |

**Returns:** `(optional {name, registered-at, active})` -- issuer data or `none`.

---

#### `get-skill`

Returns skill details for a given skill ID.

| Parameter | Type | Description |
|-----------|------|-------------|
| `skill-id` | `uint` | Skill ID to look up |

**Returns:** `(optional {name, description, category, creator, created-at, attestation-threshold, active})` -- skill data or `none`.

---

#### `get-credential`

Returns credential details for a given credential ID.

| Parameter | Type | Description |
|-----------|------|-------------|
| `credential-id` | `uint` | Credential ID to look up |

**Returns:** `(optional {skill-id, recipient, issued-at, status, attestation-count})` -- credential data or `none`.

---

#### `get-attestation`

Checks whether a specific principal has attested to a given credential.

| Parameter | Type | Description |
|-----------|------|-------------|
| `credential-id` | `uint` | Credential ID to check |
| `attester` | `principal` | Address of the attester |

**Returns:** `(optional {attested-at})` -- attestation data or `none`.

---

#### `get-credential-by-recipient-skill`

Looks up a credential ID by recipient and skill combination.

| Parameter | Type | Description |
|-----------|------|-------------|
| `recipient` | `principal` | Recipient address |
| `skill-id` | `uint` | Skill ID |

**Returns:** `(optional uint)` -- credential ID or `none`.

---

#### `is-credential-verified`

Checks whether a credential has met its skill's attestation threshold and is currently active.

| Parameter | Type | Description |
|-----------|------|-------------|
| `credential-id` | `uint` | Credential ID to check |

**Returns:** `bool` -- `true` if the credential is active and its attestation count meets or exceeds the threshold.

---

#### `is-registered-issuer`

Checks whether a principal is a registered and active issuer.

| Parameter | Type | Description |
|-----------|------|-------------|
| `who` | `principal` | Address to check |

**Returns:** `bool` -- `true` if the address is an active issuer.

---

#### `get-issuer-skill-count`

Returns the number of skills created by a given issuer.

| Parameter | Type | Description |
|-----------|------|-------------|
| `who` | `principal` | Issuer address |

**Returns:** `uint` -- number of skills created.

---

#### `get-recipient-credential-count`

Returns the number of credentials held by a given recipient.

| Parameter | Type | Description |
|-----------|------|-------------|
| `who` | `principal` | Recipient address |

**Returns:** `uint` -- number of credentials held.

---

#### `get-next-skill-id`

Returns the next skill ID that will be assigned. Useful for frontends to anticipate the ID of a skill about to be created.

**Returns:** `uint`

---

#### `get-next-credential-id`

Returns the next credential ID that will be assigned. Useful for frontends to anticipate the ID of a credential about to be issued.

**Returns:** `uint`

---

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| `u100` | `ERR-NOT-AUTHORIZED` | Caller is not authorized to perform this action |
| `u101` | `ERR-SKILL-NOT-FOUND` | The specified skill ID does not exist or is inactive |
| `u102` | `ERR-CREDENTIAL-NOT-FOUND` | The specified credential ID does not exist |
| `u103` | `ERR-ALREADY-ATTESTED` | The caller has already attested to this credential |
| `u104` | `ERR-SELF-ATTESTATION` | Cannot attest to or issue a credential to oneself |
| `u105` | `ERR-CREDENTIAL-REVOKED` | The credential has already been revoked |
| `u106` | `ERR-INVALID-INPUT` | Input validation failed (empty name, zero threshold, etc.) |
| `u107` | `ERR-ISSUER-NOT-REGISTERED` | The caller is not a registered or active issuer |
| `u108` | `ERR-ALREADY-REGISTERED` | The caller is already registered as an issuer |
| `u109` | `ERR-SKILL-EXISTS` | The skill already exists (reserved for future use) |
| `u110` | `ERR-THRESHOLD-NOT-MET` | The attestation threshold has not been met (reserved for future use) |

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or later)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for deployment)
- Node.js 18+ (optional, for frontend integration)

### Setup

1. **Install Clarinet** (if not already installed):

```bash
brew install clarinet
```

Or download from the [Clarinet releases page](https://github.com/hirosystems/clarinet/releases).

2. **Create a new Clarinet project**:

```bash
clarinet new skillstamp-project
cd skillstamp-project
```

3. **Add the contract**:

```bash
clarinet contract new skill-stamp
```

4. **Replace the generated contract** with the SkillStamp contract source:

Copy the SkillStamp contract code into `contracts/skill-stamp.clar`.

5. **Verify the project configuration** in `Clarinet.toml`:

```toml
[contracts.skill-stamp]
path = "contracts/skill-stamp.clar"
clarity_version = 2
epoch = 2.5
```

---

## Testing

### Run the Clarinet Console

Launch an interactive REPL to test contract functions:

```bash
clarinet console
```

### Example Console Session

```clarity
;; Register as an issuer
(contract-call? .skill-stamp register-issuer u"Stacks Academy")

;; Create a skill
(contract-call? .skill-stamp create-skill
  u"Clarity Development"
  u"Proficiency in writing Clarity smart contracts"
  u"Blockchain"
  u3)

;; Issue a credential to a recipient (from a different address)
(contract-call? .skill-stamp issue-credential u1 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)

;; Check credential details
(contract-call? .skill-stamp get-credential u1)

;; Check verification status
(contract-call? .skill-stamp is-credential-verified u1)
```

### Unit Tests

Create test files in the `tests/` directory. Example test file at `tests/skill-stamp.test.ts`:

```typescript
import { describe, expect, it } from "vitest";
import { Cl } from "@stacks/transactions";

const accounts = simnet.getAccounts();
const deployer = accounts.get("deployer")!;
const wallet1 = accounts.get("wallet_1")!;
const wallet2 = accounts.get("wallet_2")!;

describe("SkillStamp", () => {
  it("allows issuer registration", () => {
    const result = simnet.callPublicFn(
      "skill-stamp",
      "register-issuer",
      [Cl.stringUtf8("Test Issuer")],
      deployer
    );
    expect(result.result).toBeOk(Cl.bool(true));
  });

  it("prevents duplicate issuer registration", () => {
    simnet.callPublicFn(
      "skill-stamp",
      "register-issuer",
      [Cl.stringUtf8("Test Issuer")],
      deployer
    );
    const result = simnet.callPublicFn(
      "skill-stamp",
      "register-issuer",
      [Cl.stringUtf8("Duplicate")],
      deployer
    );
    expect(result.result).toBeErr(Cl.uint(108));
  });

  it("allows skill creation by registered issuers", () => {
    simnet.callPublicFn(
      "skill-stamp",
      "register-issuer",
      [Cl.stringUtf8("Academy")],
      deployer
    );
    const result = simnet.callPublicFn(
      "skill-stamp",
      "create-skill",
      [
        Cl.stringUtf8("Solidity"),
        Cl.stringUtf8("Smart contract language"),
        Cl.stringUtf8("Blockchain"),
        Cl.uint(2),
      ],
      deployer
    );
    expect(result.result).toBeOk(Cl.uint(1));
  });

  it("prevents self-attestation on credential issuance", () => {
    simnet.callPublicFn(
      "skill-stamp",
      "register-issuer",
      [Cl.stringUtf8("Academy")],
      deployer
    );
    simnet.callPublicFn(
      "skill-stamp",
      "create-skill",
      [
        Cl.stringUtf8("Clarity"),
        Cl.stringUtf8("Clarity language"),
        Cl.stringUtf8("Blockchain"),
        Cl.uint(1),
      ],
      deployer
    );
    const result = simnet.callPublicFn(
      "skill-stamp",
      "issue-credential",
      [Cl.uint(1), Cl.standardPrincipal(deployer)],
      deployer
    );
    expect(result.result).toBeErr(Cl.uint(104));
  });
});
```

Run tests:

```bash
clarinet test
```

---

## Deployment

### Testnet Deployment

1. **Configure your deployment plan** in `deployments/default.devnet-plan.yaml` or generate a testnet plan:

```bash
clarinet deployments generate --testnet
```

2. **Update the deployment plan** (`deployments/default.testnet-plan.yaml`) with your testnet account details and ensure the contract path is correct.

3. **Deploy to testnet**:

```bash
clarinet deployments apply --testnet
```

4. **Verify deployment** by checking the transaction on the [Stacks Explorer (Testnet)](https://explorer.stacks.co/?chain=testnet).

### Mainnet Deployment

1. **Generate a mainnet deployment plan**:

```bash
clarinet deployments generate --mainnet
```

2. **Review and update** `deployments/default.mainnet-plan.yaml` with your mainnet wallet and desired settings.

3. **Deploy to mainnet**:

```bash
clarinet deployments apply --mainnet
```

**Important considerations for mainnet deployment:**

- The `CONTRACT-OWNER` is set to `tx-sender` at deploy time. Ensure you deploy from the intended owner address.
- The contract owner has the ability to deactivate any issuer. Guard the deploying wallet accordingly.
- Contract deployment is irreversible. Thoroughly test on devnet and testnet before mainnet deployment.

---

## Usage Examples

### Workflow: End-to-End Credential Issuance and Verification

```
1. Issuer A registers             -> register-issuer("Stacks Academy")
2. Issuer A creates a skill       -> create-skill("Clarity Dev", ..., threshold: 3)
3. Issuer A issues credential     -> issue-credential(skill-id: 1, recipient: Bob)
   (attestation count: 1)
4. Issuer B attests                -> attest-credential(credential-id: 1)
   (attestation count: 2)
5. Issuer C attests                -> attest-credential(credential-id: 1)
   (attestation count: 3)
6. Credential is now verified     -> is-credential-verified(1) returns true
7. Bob can revoke if desired      -> revoke-credential(credential-id: 1)
```

### Querying Credentials

```clarity
;; Look up a credential by recipient and skill
(contract-call? .skill-stamp get-credential-by-recipient-skill
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG u1)

;; Check if verified
(contract-call? .skill-stamp is-credential-verified u1)

;; Get attestation details
(contract-call? .skill-stamp get-attestation u1
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

---

## License

This project is open source. See the LICENSE file for details.