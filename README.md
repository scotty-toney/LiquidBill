# LiquidBill

A decentralized invoice tokenization system built on the Stacks blockchain that allows invoice holders to tokenize their receivables as NFTs and trade them on secondary markets.

## Overview

LiquidBill transforms traditional invoicing by enabling invoice holders to convert their accounts receivable into tradeable NFT tokens. This creates liquidity for businesses waiting for payment, allowing them to sell their invoices at a discount to investors or other parties who can collect the full amount when the debtor pays.

## Features

- **Invoice Tokenization**: Create invoices as unique NFTs with metadata including debtor, amount, due date, and description
- **Secondary Market Trading**: List and sell invoice tokens on a built-in marketplace before payment is due
- **Direct Payment Settlement**: Debtors can pay invoices directly, transferring funds to the current token holder
- **Ownership Transfers**: Transfer invoice ownership between parties with full on-chain transparency
- **Payment Status Tracking**: Real-time verification of invoice payment status
- **Automatic NFT Burning**: Invoice tokens are automatically burned after payment is completed

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 2
- **Epoch**: 2.5
- **Token Standard**: NFT (Non-Fungible Token)
- **Currency**: STX (microSTX)

## Contract Architecture

### Data Structures

**Non-Fungible Token**
- `invoice`: Unique NFT representing each invoice

**Data Variables**
- `invoice-id-nonce`: Counter for generating unique invoice IDs

**Data Maps**
- `invoices`: Stores invoice details (issuer, debtor, amount, due date, payment status, description)
- `listings`: Tracks marketplace listings with seller, price, and active status

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action restricted to contract owner |
| u101 | err-not-token-owner | Caller is not the token owner |
| u102 | err-invoice-not-found | Invoice does not exist |
| u103 | err-invoice-already-exists | Invoice ID already in use |
| u104 | err-invoice-already-paid | Invoice has already been paid |
| u105 | err-invalid-amount | Invalid amount specified |
| u106 | err-payment-failed | Payment transaction failed |
| u107 | err-unauthorized | Caller not authorized for this action |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v14 or higher)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd LiquidBill
```

2. Navigate to the contract directory:
```bash
cd LiquidBill_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify installation:
```bash
clarinet check
```

## Usage Examples

### Creating an Invoice

```clarity
;; Create an invoice for 1000 STX due at block height 100000
(contract-call? .LiquidBill create-invoice
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; debtor address
  u1000000000                                     ;; amount in microSTX (1000 STX)
  u100000                                         ;; due date (block height)
  "Payment for services rendered")                ;; description
```

### Listing an Invoice for Sale

```clarity
;; List invoice #1 for sale at 900 STX (10% discount)
(contract-call? .LiquidBill list-for-sale
  u1                  ;; invoice-id
  u900000000)         ;; price in microSTX (900 STX)
```

### Purchasing an Invoice

```clarity
;; Purchase invoice #1 from the marketplace
(contract-call? .LiquidBill purchase-invoice u1)
```

### Paying an Invoice

```clarity
;; Debtor pays the invoice (must be called by the debtor)
(contract-call? .LiquidBill pay-invoice u1)
```

### Canceling a Listing

```clarity
;; Cancel an active listing
(contract-call? .LiquidBill cancel-listing u1)
```

### Transferring Invoice Ownership

```clarity
;; Transfer invoice directly to another party (off-marketplace)
(contract-call? .LiquidBill transfer-invoice
  u1                                              ;; invoice-id
  tx-sender                                       ;; sender (must be caller)
  'ST2JHG361ZXG51QTKY2NQCVBPPRRE2KZB1HR05NNC)    ;; recipient
```

## Contract Functions Documentation

### Public Functions

#### create-invoice
```clarity
(define-public (create-invoice
  (debtor principal)
  (amount uint)
  (due-date uint)
  (description (string-ascii 256)))
  (response uint uint))
```
Creates a new invoice token and mints it to the caller.

**Parameters:**
- `debtor`: Principal address of the party who owes payment
- `amount`: Invoice amount in microSTX
- `due-date`: Block height when payment is due
- `description`: ASCII description of the invoice (max 256 characters)

**Returns:** Invoice ID on success

**Requirements:**
- Amount must be greater than 0
- Due date must be in the future

---

#### transfer-invoice
```clarity
(define-public (transfer-invoice
  (invoice-id uint)
  (sender principal)
  (recipient principal))
  (response bool uint))
```
Transfers invoice ownership from sender to recipient.

**Parameters:**
- `invoice-id`: ID of the invoice to transfer
- `sender`: Current owner (must be tx-sender)
- `recipient`: New owner principal

**Returns:** true on success

**Requirements:**
- Caller must be the sender
- Invoice must exist

---

#### list-for-sale
```clarity
(define-public (list-for-sale
  (invoice-id uint)
  (price uint))
  (response bool uint))
```
Lists an invoice for sale on the secondary market.

**Parameters:**
- `invoice-id`: ID of the invoice to list
- `price`: Asking price in microSTX

**Returns:** true on success

**Requirements:**
- Caller must own the invoice
- Price must be greater than 0
- Invoice must not be paid

---

#### cancel-listing
```clarity
(define-public (cancel-listing
  (invoice-id uint))
  (response bool uint))
```
Cancels an active marketplace listing.

**Parameters:**
- `invoice-id`: ID of the invoice listing to cancel

**Returns:** true on success

**Requirements:**
- Caller must be the seller

---

#### purchase-invoice
```clarity
(define-public (purchase-invoice
  (invoice-id uint))
  (response bool uint))
```
Purchases an invoice from the marketplace.

**Parameters:**
- `invoice-id`: ID of the invoice to purchase

**Returns:** true on success

**Requirements:**
- Listing must be active
- Invoice must not be paid
- Buyer must have sufficient STX balance

**Effects:**
- Transfers STX from buyer to seller
- Transfers NFT from seller to buyer
- Deactivates the listing

---

#### pay-invoice
```clarity
(define-public (pay-invoice
  (invoice-id uint))
  (response bool uint))
```
Allows the debtor to pay an invoice.

**Parameters:**
- `invoice-id`: ID of the invoice to pay

**Returns:** true on success

**Requirements:**
- Caller must be the debtor
- Invoice must not already be paid
- Debtor must have sufficient STX balance

**Effects:**
- Transfers STX from debtor to current invoice holder
- Marks invoice as paid
- Burns the NFT

---

### Read-Only Functions

#### get-invoice
```clarity
(define-read-only (get-invoice
  (invoice-id uint))
  (optional {...}))
```
Retrieves invoice details.

**Returns:** Optional invoice data including issuer, debtor, amount, due-date, issued-at, paid status, and description

---

#### get-invoice-owner
```clarity
(define-read-only (get-invoice-owner
  (invoice-id uint))
  (response (optional principal) uint))
```
Gets the current owner of an invoice NFT.

**Returns:** Optional principal of the current owner

---

#### get-listing
```clarity
(define-read-only (get-listing
  (invoice-id uint))
  (optional {...}))
```
Retrieves marketplace listing details.

**Returns:** Optional listing data including seller, price, and active status

---

#### get-last-invoice-id
```clarity
(define-read-only (get-last-invoice-id)
  (response uint uint))
```
Gets the most recently created invoice ID.

**Returns:** Current invoice ID nonce value

---

#### is-invoice-paid
```clarity
(define-read-only (is-invoice-paid
  (invoice-id uint))
  (response bool uint))
```
Checks if an invoice has been paid.

**Returns:** Boolean indicating payment status

---

## Deployment Guide

### Development Network (Devnet)

1. Start the local development network:
```bash
clarinet integrate
```

2. Deploy the contract:
```bash
clarinet deploy --devnet
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

### Mainnet Deployment

1. **IMPORTANT**: Thoroughly test on devnet and testnet first

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

## Testing

Run the test suite:
```bash
clarinet test
```

Run contract checks:
```bash
clarinet check
```

## Security Considerations

### Access Control
- Invoice creation is open to all users
- Only invoice owners can list their invoices for sale
- Only debtors can pay their invoices
- Transfer functions verify ownership before execution

### Payment Security
- All STX transfers use try! to ensure atomic transactions
- Failed payments will revert the entire transaction
- Invoice NFTs are burned after payment to prevent double-spending

### Potential Risks
- **Due Date Enforcement**: The contract does not automatically enforce due dates. Debtors can pay late without penalty (implementation detail for business layer)
- **Dispute Resolution**: No built-in mechanism for handling invoice disputes
- **Debtor Verification**: Contract assumes debtor addresses are correct; no verification of debtor consent
- **Price Manipulation**: No minimum/maximum price constraints on marketplace listings

### Best Practices
- Verify debtor addresses before creating invoices
- Include detailed descriptions for invoice transparency
- Consider using multi-sig for high-value invoices
- Implement off-chain agreements for legal enforceability
- Monitor invoice due dates and payment status regularly

## Use Cases

1. **Small Business Cash Flow**: Businesses can sell invoices for immediate liquidity instead of waiting for payment
2. **Invoice Factoring**: Factors can purchase invoices at a discount and collect the full amount
3. **Supply Chain Finance**: Suppliers can tokenize receivables and access working capital
4. **Investment Opportunities**: Investors can buy invoice portfolios as fixed-income alternatives

## License

[Specify your license here]

## Contributing

[Add contribution guidelines here]

## Contact

[Add contact information here]

## Version History

- **v1.0.0** - Initial release with core invoice tokenization and marketplace functionality
