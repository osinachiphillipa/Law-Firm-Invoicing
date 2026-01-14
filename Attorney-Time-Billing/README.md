# Legal Time Tracking & Billing Smart Contract

## Overview

This smart contract provides a blockchain-based system for transparent legal billing on the Stacks blockchain. It manages attorney time entries, client invoices, and payment processing while maintaining immutable audit trails for all billable hours, case management, and financial transactions.

## Features

- Client and attorney registration with profile management
- Legal case creation and tracking
- Time entry logging with billable/non-billable classification
- Invoice generation and payment processing
- Attorney-client engagement management
- Platform commission system
- Comprehensive access control and validation

## Contract Constants

### Error Codes

- `ERR-UNAUTHORIZED-ACCESS (u100)`: Insufficient permissions
- `ERR-CLIENT-NOT-FOUND (u101)`: Client ID does not exist
- `ERR-ATTORNEY-NOT-FOUND (u102)`: Attorney ID does not exist
- `ERR-INVALID-AMOUNT (u103)`: Invalid monetary amount
- `ERR-INVALID-BILLING-RATE (u104)`: Hourly rate outside acceptable range
- `ERR-INVOICE-NOT-FOUND (u105)`: Invoice ID does not exist
- `ERR-INVOICE-ALREADY-SETTLED (u106)`: Invoice already paid or cancelled
- `ERR-INSUFFICIENT-PAYMENT (u107)`: Payment amount too low
- `ERR-TIME-RECORD-NOT-FOUND (u108)`: Time entry does not exist
- `ERR-INVALID-TIME-ENTRY (u109)`: Time duration invalid
- `ERR-CLIENT-ALREADY-REGISTERED (u110)`: Client ID already in use
- `ERR-ATTORNEY-ALREADY-REGISTERED (u111)`: Attorney ID already in use
- `ERR-INVALID-STATUS-VALUE (u112)`: Status value not recognized
- `ERR-CASE-NOT-FOUND (u113)`: Case ID does not exist
- `ERR-CASE-ALREADY-EXISTS (u114)`: Case ID already in use
- `ERR-INVALID-INPUT-DATA (u115)`: General input validation failure
- `ERR-INVALID-EMAIL-FORMAT (u116)`: Email format invalid
- `ERR-INVALID-NAME-FORMAT (u117)`: Name format invalid
- `ERR-INVALID-PRACTICE-AREA (u118)`: Practice area format invalid
- `ERR-INVALID-CASE-TITLE (u119)`: Case title format invalid
- `ERR-INVALID-DESCRIPTION (u120)`: Description format invalid
- `ERR-INVALID-DUE-PERIOD (u121)`: Due date offset invalid
- `ERR-INVALID-SERVICE-FEE (u122)`: Platform commission rate invalid
- `ERR-INVALID-DUE-DATE (u123)`: Due date invalid

### Validation Boundaries

- Minimum hourly rate: 50 STX
- Maximum hourly rate: 10,000 STX
- Minimum billable time: 1 minute
- Maximum daily time: 1,440 minutes (24 hours)
- Default platform commission: 5%

## Data Structures

### Client Profile

```clarity
{
    full-name: (string-ascii 100),
    email-address: (string-ascii 100),
    wallet-address: principal,
    is-active: bool,
    registration-block: uint
}
```

### Attorney Profile

```clarity
{
    full-name: (string-ascii 100),
    email-address: (string-ascii 100),
    wallet-address: principal,
    billing-rate-per-hour: uint,
    practice-area: (string-ascii 50),
    is-active: bool,
    registration-block: uint
}
```

### Case

```clarity
{
    associated-client-id: uint,
    assigned-attorney-id: uint,
    case-title: (string-ascii 200),
    case-description: (string-ascii 500),
    current-status: (string-ascii 20),
    creation-block: uint,
    last-update-block: uint
}
```

### Time Entry

```clarity
{
    related-case-id: uint,
    recording-attorney-id: uint,
    billed-client-id: uint,
    work-description: (string-ascii 500),
    time-spent-minutes: uint,
    applied-hourly-rate: uint,
    calculated-amount: uint,
    entry-date-block: uint,
    is-billable: bool,
    is-invoiced: bool
}
```

### Invoice

```clarity
{
    billing-client-id: uint,
    billing-attorney-id: uint,
    related-case-id: uint,
    invoice-total-amount: uint,
    amount-paid: uint,
    payment-status: (string-ascii 20),
    due-date-block: uint,
    creation-block: uint,
    payment-date-block: (optional uint)
}
```

## Public Functions

### Registration

#### `register-client`
```clarity
(register-client (name (string-ascii 100)) (email (string-ascii 100)) (wallet principal))
```
Registers a new client in the system. Only callable by contract owner.

**Parameters:**
- `name`: Client's full name (1-99 characters)
- `email`: Client's email address (6-99 characters)
- `wallet`: Client's Stacks wallet address

**Returns:** Client ID on success

#### `register-attorney`
```clarity
(register-attorney (name (string-ascii 100)) (email (string-ascii 100)) 
                   (wallet principal) (hourly-rate uint) (specialization (string-ascii 50)))
```
Registers a new attorney with billing credentials. Only callable by contract owner.

**Parameters:**
- `name`: Attorney's full name
- `email`: Attorney's email address
- `wallet`: Attorney's Stacks wallet address
- `hourly-rate`: Billing rate per hour (50-10,000 STX)
- `specialization`: Practice area (1-49 characters)

**Returns:** Attorney ID on success

### Case Management

#### `create-case`
```clarity
(create-case (client-id uint) (attorney-id uint) (title (string-ascii 200)) 
             (description (string-ascii 500)))
```
Creates a new legal case linking a client and attorney. Only callable by contract owner.

**Returns:** Case ID on success

#### `update-case-status`
```clarity
(update-case-status (case-id uint) (new-status (string-ascii 20)))
```
Updates the status of an existing case. Only callable by contract owner.

**Valid statuses:** "active", "closed", "pending"

### Time Tracking

#### `log-time-entry`
```clarity
(log-time-entry (case-id uint) (attorney-id uint) (description (string-ascii 500)) 
                (minutes uint) (billable bool))
```
Records a time entry for billable work. Callable by contract owner or the assigned attorney.

**Parameters:**
- `case-id`: Associated case
- `attorney-id`: Recording attorney
- `description`: Work description
- `minutes`: Time spent (1-1440 minutes)
- `billable`: Whether entry is billable

**Returns:** Time entry ID on success

### Invoicing

#### `create-invoice`
```clarity
(create-invoice (client-id uint) (attorney-id uint) (case-id uint) 
                (due-date-offset-blocks uint))
```
Generates a new invoice for client billing. Only callable by contract owner.

**Returns:** Invoice ID on success

#### `set-invoice-total`
```clarity
(set-invoice-total (invoice-id uint) (new-total-amount uint))
```
Updates the total amount for a pending invoice. Only callable by contract owner.

#### `pay-invoice`
```clarity
(pay-invoice (invoice-id uint))
```
Processes client payment for an invoice. Only callable by the billed client.

**Note:** Automatically deducts platform commission (default 5%)

#### `mark-invoice-overdue`
```clarity
(mark-invoice-overdue (invoice-id uint))
```
Marks a pending invoice as overdue if past due date. Only callable by contract owner.

### Account Management

#### `update-attorney-rate`
```clarity
(update-attorney-rate (attorney-id uint) (new-rate uint))
```
Updates an attorney's billing rate. Callable by contract owner or the attorney.

#### `deactivate-client`
```clarity
(deactivate-client (client-id uint))
```
Deactivates a client account while preserving history. Only callable by contract owner.

#### `deactivate-attorney`
```clarity
(deactivate-attorney (attorney-id uint))
```
Deactivates an attorney account while preserving history. Only callable by contract owner.

### Engagement Management

#### `create-engagement`
```clarity
(create-engagement (client-id uint) (attorney-id uint) (retainer-amount uint))
```
Creates a formal attorney-client relationship with retainer. Only callable by contract owner.

### Platform Administration

#### `update-platform-commission`
```clarity
(update-platform-commission (new-commission-rate uint))
```
Updates the platform commission rate (maximum 20%). Only callable by contract owner.

## Read-Only Functions

- `fetch-client-profile (client-id uint)`: Retrieves client profile
- `fetch-attorney-profile (attorney-id uint)`: Retrieves attorney profile
- `fetch-case-details (case-id uint)`: Retrieves case details
- `fetch-time-entry (entry-id uint)`: Retrieves time entry details
- `fetch-invoice-details (invoice-id uint)`: Retrieves invoice details
- `fetch-invoice-line-item (invoice-id uint) (time-entry-id uint)`: Retrieves invoice line item
- `fetch-platform-commission-rate`: Returns current platform commission rate
- `fetch-attorney-client-engagement (client-id uint) (attorney-id uint)`: Retrieves engagement details
- `compute-billing-amount (minutes uint) (hourly-rate uint)`: Calculates billing amount
- `fetch-unbilled-time-for-case (case-id uint)`: Returns total unbilled time for a case

## Usage Example

```clarity
;; Register a client
(contract-call? .legal-billing register-client 
    "John Doe" 
    "john@example.com" 
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Register an attorney
(contract-call? .legal-billing register-attorney 
    "Jane Smith" 
    "jane@lawfirm.com" 
    'SP3FGQ8Z7JY9BWYZ5WM53E0M9NK7WHJF0691NZ159
    u250
    "Corporate Law")

;; Create a case
(contract-call? .legal-billing create-case u1 u1 
    "Contract Dispute Resolution" 
    "Client seeking resolution of vendor contract dispute")

;; Log time entry
(contract-call? .legal-billing log-time-entry u1 u1 
    "Initial client consultation and case assessment" 
    u120 
    true)

;; Create and process invoice
(contract-call? .legal-billing create-invoice u1 u1 u1 u1000)
(contract-call? .legal-billing set-invoice-total u1 u5000)
(contract-call? .legal-billing pay-invoice u1)
```