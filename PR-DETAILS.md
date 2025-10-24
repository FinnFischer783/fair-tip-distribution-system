## Overview

This PR introduces a complete blockchain-based tip distribution system designed for the restaurant and service industry. The implementation provides transparent, automated, and fair tip allocation through two smart contracts.

## Changes

### Contracts Added

**1. staff-shift-and-role-tracker.clar (307 lines)**
- Staff member registration and management
- Shift recording with detailed metrics
- Role-based tracking (server, bartender, host, busser, barback, manager)
- Performance scoring system
- Customer feedback integration
- Peer recognition tracking
- Seniority management
- Tip pool eligibility calculations

**2. tip-pool-calculator-and-distributor.clar (424 lines)**
- Configurable distribution formulas
- Tip pool creation and management
- Multi-factor calculation (hours, roles, performance, seniority)
- Individual staff share calculations
- Special adjustments support
- Payment recording and tracking
- Complete distribution audit trail
- Default standard formula included

## Key Features

### Staff Management
- Register staff with wallet addresses
- Track roles and seniority levels
- Manage active/inactive status
- Authorization system for managers

### Shift Tracking
- Record start/end times with automatic hour calculation
- Track customer interactions
- Document special duties
- Performance scoring (0-100)
- Automatic tip eligibility determination (minimum 2 hours)

### Distribution System
- Weighted formula calculations:
  - Hours worked: 40% weight
  - Role points: 25% weight
  - Performance: 20% weight
  - Seniority: 15% weight
- Support for multiple tip pools
- Real-time distribution status
- Transparent calculation methodology

### Feedback & Recognition
- Customer feedback (1-5 star rating)
- Detailed comments
- Peer recognition system
- Teamwork scoring

### Payment Management
- Individual payment tracking
- Multiple payment methods support
- Duplicate payment prevention
- Complete payment history

## Technical Details

- **Language**: Clarity
- **Total Lines**: 731 (combined)
- **Data Maps**: 14
- **Public Functions**: 20
- **Read-Only Functions**: 15
- **Authorization**: Role-based access control

## Testing

All contracts pass syntax validation:
```bash
clarinet check
✔ 2 contracts checked
```

## Security

- Owner-only administrative functions
- Manager authorization system
- Input validation on all public functions
- Balance checks for distributions
- Duplicate prevention mechanisms

## Business Impact

### For Staff
- Transparent tip calculations
- Fair compensation based on multiple factors
- Complete visibility into earnings
- Recognition for quality performance

### For Management
- Automated calculations
- Reduced administrative burden
- Clear audit trails
- Customizable distribution rules
- Performance insights

### For Businesses
- Reduced tip-related conflicts
- Improved staff satisfaction
- Regulatory compliance support
- Efficient operations

## Future Enhancements

Potential additions could include:
- Cross-contract integration
- Advanced reporting features
- Multi-period analytics
- Automated payroll integration
- Mobile app integration

## Documentation

Complete README included with:
- System overview
- Feature descriptions
- Installation instructions
- Configuration options
- Use cases
