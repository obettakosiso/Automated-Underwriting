# Automated Underwriting System

A blockchain-based platform for automated loan underwriting with programmable risk profiles and transparent approval workflows.

## Overview

This smart contract implements an automated underwriting system that enables financial institutions and DeFi protocols to create customizable risk profiles, process loan applications, and manage borrower approvals with complete transparency and immutability.

## Key Features

- **Risk Profile Management**: Create lending tiers with custom parameters
- **Automated Collateral Handling**: Smart contract-managed fund deposits
- **Borrower Whitelisting**: Controlled access through underwriter approval
- **Application Processing**: Streamlined loan request workflows
- **Decision Recording**: Immutable approval/denial history
- **Role-Based Access**: Separation between underwriters and borrowers

## Architecture

### Risk Profiles
Define lending parameters including:
- Profile identification and labeling
- Available capital pool
- Base and maximum loan thresholds
- Approved borrower registry
- Lead underwriter assignment
- Review timeline constraints

### Loan Applications
Track requests with:
- Associated risk profile
- Applicant identity
- Requested loan amount
- Decision status
- Submission timestamp

## Core Functions

### System Administration

**enable-system**
Activates the underwriting platform (admin-only, one-time).

**establish-profile**
```clarity
(establish-profile 
  (profile-label (string-ascii 50))
  (base-loan-size uint)
  (max-loan-amount uint)
  (lead-underwriter principal)
  (review-window uint))
```
Creates a new risk profile with specified lending parameters.

### Capital Operations

**deposit-collateral**
```clarity
(deposit-collateral (profile-id uint))
```
Deposits capital into a risk profile's lending pool.

**approve-borrower**
```clarity
(approve-borrower (profile-id uint) (borrower principal))
```
Underwriter adds qualified borrowers to the approved list.

### Application Workflow

**file-application**
```clarity
(file-application (profile-id uint) (requested-amount uint))
```
Approved borrowers submit loan requests.

**render-decision**
```clarity
(render-decision (application-id uint) (grant bool))
```
Underwriter approves or denies loan applications.

**reassign-underwriter**
```clarity
(reassign-underwriter (profile-id uint) (new-underwriter principal))
```
Transfers underwriting responsibility.

### Query Functions

- `query-profile`: Retrieve risk profile details
- `query-application`: Fetch application status
- `query-record`: Access activity logs
- `total-records`: Get total recorded activities

## Security Model

- Admin-controlled system activation
- Underwriter authorization for critical operations
- Borrower registry validation
- Capital sufficiency checks before disbursement
- Time-window enforcement for applications
- Comprehensive audit trail

## Use Cases

1. **DeFi Lending Protocols**: Automated loan origination
2. **Microfinance Platforms**: Small business lending
3. **P2P Lending Networks**: Peer-to-peer credit markets
4. **Credit Unions**: Member loan management
5. **Invoice Financing**: Working capital solutions

## Error Codes

| Code | Description |
|------|-------------|
| u300 | Admin privileges required |
| u301 | System not enabled |
| u302 | System already running |
| u303 | Invalid risk profile |
| u304 | Insufficient balance |
| u305 | Not approved borrower |
| u306 | Invalid application |
| u307 | Missing required criteria |
| u308 | Zero amount not allowed |
| u309 | Risk parameters exceeded |
| u310 | Bad reference ID |
| u311 | Disbursement failed |
| u312 | Not authorized underwriter |
| u313 | Role conflict detected |
| u314 | Invalid activity record |
| u315 | Deadline has passed |

## Integration Examples

### Creating a Risk Profile
```clarity
(contract-call? .underwriting establish-profile 
  "Conservative" 
  u1000000 
  u5000000 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u1000)
```

### Processing Applications
```clarity
;; Borrower applies
(contract-call? .underwriting file-application u1 u2500000)

;; Underwriter decides
(contract-call? .underwriting render-decision u1 true)
```

## Testing Checklist

- [ ] System initialization
- [ ] Profile creation with various parameters
- [ ] Collateral deposit mechanics
- [ ] Borrower approval flow
- [ ] Application submission
- [ ] Decision rendering (both grant and deny)
- [ ] Underwriter reassignment
- [ ] Time window validations
- [ ] Error condition handling

## Deployment

```bash
clarinet contract deploy automated-underwriting
```

## Audit Considerations

- Capital flow tracking
- Role separation enforcement
- Time-based constraint validation
- Error handling completeness
- State transition logic
