It helps communities register shelters, submit emergency housing requests, and approve/track
allocations, with lightweight on-chain governance to toggle emergency mode.

Goals
- Transparent coordination of limited shelter capacity
- Simple DAO membership and voting (no tokens, no cross-contract calls)
- Clean, auditable state for shelters, requests, and proposals

Key Features
- Admin bootstrap via one-time init
- Members list managed by admin
- Register shelters with capacity and managers
- Citizens request housing (family size)
- Admin approves/allocates requests to shelters within capacity
- Check-in and check-out to track occupancy
- Donations recorded as pledges (no on-chain transfers here)
- DAO proposals for toggling emergency mode

Non-Goals
- No cross-contract calls or traits
- No fungible or NFT tokens
- No oracles or off-chain integrations

Data Model (simplified)
- Members: principal -> {active, joined-at}
- Shelters: id -> {name, capacity, occupancy, active, manager}
- Requests: id -> {requester, family-size, status, shelter-id?, created-at}
- Proposals: id -> {proposer, kind, param-bool?, description, open, yes, no, executed}
- Votes: {proposal, voter} -> bool
- Donations: principal -> total-pledged

Governance
- Members can create proposals
- Anyone can vote once per proposal
- Simple majority (yes > no) on finalize
- Executable action: set emergency-mode true/false

Lifecycle
1) Admin calls init (once) to become admin and a member
2) Admin adds members and shelters
3) Citizens submit requests; admin approves and allocates to shelters if capacity allows
4) Check-in/out updates occupancy
5) Members can propose to toggle emergency mode; voting and finalize execute it

Local Development
- Create project: clarinet new shelterix
- Check contracts: clarinet check
- Files: contracts/shelterix-dao.clar, Clarinet.toml, package.json, README.md

Security Notes
- No assumptions of trustless capacity verification
- Admin controls membership and approvals
- Keep contract simple to reduce attack surface

License
- MIT (adjust as needed)
