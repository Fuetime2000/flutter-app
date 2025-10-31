# Call Feature with Wallet Deduction - Implementation Summary

## Overview
Successfully implemented call functionality with automatic wallet deduction of Rs. 2.5 per call across profile cards and user profile screens.

## Key Components Created

### 1. CallProvider (`lib/providers/call_provider.dart`)
- Manages call state and operations
- Handles wallet balance checking and deduction
- Integrates with API for call initiation and status updates
- Provides error handling for insufficient balance scenarios

### 2. InsufficientBalanceDialog (`lib/widgets/insufficient_balance_dialog.dart`)
- Modal dialog displayed when user has insufficient wallet balance
- Shows current balance and required amount
- Provides "Add Money" button that navigates to wallet screen

### 3. API Service Extensions (`lib/services/api_service.dart`)
- Added `deductFromWallet()` method for wallet deductions
- Added `handleCall()` method for call API integration
- Added endpoints: `/api/v1/wallet/deduct` and `/api/v1/call`

## Updated Components

### 1. ProfileCard (`lib/widgets/profile_card.dart`)
- Updated call button to use `_handleCallButtonPressed()` method
- Integrated wallet deduction before launching phone dialer
- Added error handling and insufficient balance dialog

### 2. NewUserProfileScreen (`lib/screens/new_user_profile_screen.dart`)
- Updated `_makePhoneCall()` method with wallet deduction logic
- Added provider integration for call and wallet functionality
- Implemented loading states and error handling

### 3. Main App (`lib/main.dart`)
- Registered `CallProvider` in the MultiProvider setup
- Now available throughout the app via Provider.of<CallProvider>()

## Call Flow

1. **User clicks call button** → Triggers `_handleCallButtonPressed()` or `_makePhoneCall()`
2. **Wallet balance check** → Fetches current wallet balance from API
3. **Balance validation** → Checks if balance >= Rs. 2.5
4. **Insufficient balance** → Shows dialog with "Add Money" option
5. **Sufficient balance** → Deducts Rs. 2.5 from wallet via API
6. **Call initiation** → Sends call data to backend API
7. **Phone dialer launch** → Opens native phone app with target number

## API Integration

### Wallet Deduction Endpoint
```
POST /api/v1/wallet/deduct
{
  "amount": 2.5,
  "description": "Call charge"
}
```

### Call Initiation Endpoint
```
POST /api/v1/call
{
  "caller_id": <current_user_id>,
  "callee_id": <target_user_id>,
  "status": "initiated"
}
```

## Error Handling
- Network errors with user-friendly messages
- Insufficient balance with add money prompt
- Authentication errors with session management
- Phone dialer launch failures

## Testing
- Created basic test file (`test/call_functionality_test.dart`)
- Validates provider initialization and API endpoint configuration
- Ready for integration testing with backend API

## Usage
The call feature is now active on:
- Profile cards in search results and lists
- New user profile screen detail view
- All locations where profile cards are displayed

Users will automatically have Rs. 2.5 deducted from their wallet when making calls, with proper balance validation and error handling.
