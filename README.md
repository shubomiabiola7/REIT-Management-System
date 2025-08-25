# REIT Management System

A comprehensive Real Estate Investment Trust (REIT) management system built with Clarity smart contracts on the Stacks blockchain.

## Overview

This system provides a complete solution for managing REIT operations including property acquisition, rental income collection, maintenance coordination, investor reporting, and regulatory compliance.

## Architecture

The system consists of five interconnected smart contracts:

### 1. Property Management Contract (`property-management.clar`)
- Property acquisition and due diligence tracking
- Property registration and metadata management
- Acquisition cost and valuation tracking
- Due diligence status and documentation

### 2. Investor Management Contract (`investor-management.clar`)
- Investor registration and KYC compliance
- Share ownership tracking
- Investor classification (accredited/non-accredited)
- Dividend distribution rights management

### 3. Income Distribution Contract (`income-distribution.clar`)
- Rental income collection and tracking
- Dividend calculation and distribution
- Distribution history and reporting
- Tax reporting support

### 4. Maintenance Tracking Contract (`maintenance-tracking.clar`)
- Maintenance request management
- Capital improvement tracking
- Vendor management and payments
- Maintenance cost allocation

### 5. Compliance Reporting Contract (`compliance-reporting.clar`)
- Regulatory compliance tracking
- REIT qualification requirements
- Financial reporting and auditing
- Regulatory filing management

## Key Features

- **Property Portfolio Management**: Track all REIT properties with detailed metadata
- **Investor Relations**: Manage investor base with proper compliance
- **Income Distribution**: Automated dividend calculations and distributions
- **Maintenance Coordination**: Track property maintenance and improvements
- **Regulatory Compliance**: Ensure REIT qualification and reporting requirements

## Data Types

### Property
- Property ID (uint)
- Address and location details
- Acquisition date and cost
- Current valuation
- Due diligence status

### Investor
- Investor ID (uint)
- Principal address
- Share count
- Accreditation status
- KYC compliance status

### Income Record
- Property ID
- Income amount
- Collection date
- Distribution status

### Maintenance Request
- Request ID (uint)
- Property ID
- Request type and priority
- Cost estimate and actual cost
- Completion status

## Getting Started

1. Deploy contracts in the following order:
    - property-management.clar
    - investor-management.clar
    - income-distribution.clar
    - maintenance-tracking.clar
    - compliance-reporting.clar

2. Initialize the system by setting up the REIT administrator

3. Register properties and investors

4. Begin income collection and distribution operations

## Testing

Run the test suite with:
\`\`\`bash
npm test
\`\`\`

Tests cover all contract functions and edge cases using Vitest.

## Compliance Notes

This system is designed to help maintain REIT qualification requirements including:
- 90% income distribution requirement
- Asset diversification rules
- Investor count requirements
- Income source restrictions

Always consult with legal and tax professionals for regulatory compliance.
\`\`\`

```clar file="contracts/property-management.clar"
;; Property Management Contract
;; Handles property acquisition, due diligence, and portfolio management

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPERTY-NOT-FOUND (err u101))
(define-constant ERR-PROPERTY-EXISTS (err u102))
(define-constant ERR-INVALID-INPUT (err u103))

;; Data Variables
(define-data-var next-property-id uint u1)
(define-data-var total-portfolio-value uint u0)

;; Data Maps
(define-map properties
  { property-id: uint }
  {
    address: (string-ascii 200),
    acquisition-date: uint,
    acquisition-cost: uint,
    current-valuation: uint,
    property-type: (string-ascii 50),
    due-diligence-status: (string-ascii 20),
    is-active: bool
  }
)

(define-map property-owners
  { property-id: uint }
  { owner: principal }
)

;; Read-only functions
(define-read-only (get-property (property-id uint))
  (map-get? properties { property-id: property-id })
)

(define-read-only (get-property-owner (property-id uint))
  (map-get? property-owners { property-id: property-id })
)

(define-read-only (get-total-portfolio-value)
  (var-get total-portfolio-value)
)

(define-read-only (get-next-property-id)
  (var-get next-property-id)
)

;; Private functions
(define-private (is-authorized (caller principal))
  (is-eq caller CONTRACT-OWNER)
)

;; Public functions
(define-public (register-property 
  (address (string-ascii 200))
  (acquisition-cost uint)
  (property-type (string-ascii 50)))
  (let ((property-id (var-get next-property-id)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> acquisition-cost u0) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? properties { property-id: property-id })) ERR-PROPERTY-EXISTS)
    
    (map-set properties
      { property-id: property-id }
      {
        address: address,
        acquisition-date: block-height,
        acquisition-cost: acquisition-cost,
        current-valuation: acquisition-cost,
        property-type: property-type,
        due-diligence-status: "pending",
        is-active: true
      }
    )
    
    (map-set property-owners
      { property-id: property-id }
      { owner: tx-sender }
    )
    
    (var-set next-property-id (+ property-id u1))
    (var-set total-portfolio-value (+ (var-get total-portfolio-value) acquisition-cost))
    
    (ok property-id)
  )
)

(define-public (update-due-diligence-status 
  (property-id uint)
  (status (string-ascii 20)))
  (let ((property (unwrap! (map-get? properties { property-id: property-id }) ERR-PROPERTY-NOT-FOUND)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    
    (map-set properties
      { property-id: property-id }
      (merge property { due-diligence-status: status })
    )
    
    (ok true)
  )
)

(define-public (update-property-valuation 
  (property-id uint)
  (new-valuation uint))
  (let ((property (unwrap! (map-get? properties { property-id: property-id }) ERR-PROPERTY-NOT-FOUND)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> new-valuation u0) ERR-INVALID-INPUT)
    
    (let ((old-valuation (get current-valuation property)))
      (map-set properties
        { property-id: property-id }
        (merge property { current-valuation: new-valuation })
      )
      
      (var-set total-portfolio-value 
        (+ (- (var-get total-portfolio-value) old-valuation) new-valuation))
      
      (ok true)
    )
  )
)

(define-public (deactivate-property (property-id uint))
  (let ((property (unwrap! (map-get? properties { property-id: property-id }) ERR-PROPERTY-NOT-FOUND)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    
    (map-set properties
      { property-id: property-id }
      (merge property { is-active: false })
    )
    
    (var-set total-portfolio-value 
      (- (var-get total-portfolio-value) (get current-valuation property)))
    
    (ok true)
  )
)
