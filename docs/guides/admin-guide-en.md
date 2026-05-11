# Admin Guide — Bahá'í Service

## Getting Started

### 1. Log In
1. Open the Bahá'í Service app
2. Enter your email and password
3. If you don't have an account, register with your name, email, and password

### 2. Create a Grouping
1. After onboarding, tap the grouping name in the top bar
2. Tap "Create Grouping"
3. Enter a name (e.g., "Palermo Bahá'í Community")
4. Optional description
5. The grouping is created and you become admin automatically

### 3. Configure Sectors and Cycles
1. Go to the Admin panel (shield icon in bottom nav)
2. Tap "Sectors and Cycles"
3. In the Sectors tab, create one per zone (North, South, etc.)
4. In the Cycles tab, create activity cycles with start/end dates

## Member Management

### Invite Members
1. Admin → Members
2. Tap the person add button (+) in the top bar
3. Enter the member's email and select their role:
   - **Admin**: full control of the grouping
   - **Coordinator**: can edit activities and view reports
   - **Member**: registers activities and uses the diary

### Edit Roles and Permissions
1. In the member list, tap a member
2. Change the role or toggle specific permissions:
   - Edit activities
   - View reports
   - Manage members
   - Export data
3. Save changes

### Invitation Code
- Each grouping has a unique code
- Share it with new members so they can join via "Join with Code"
- As admin, you can regenerate it from grouping settings

## Verify Top-Ups (Payments)

When a user tops up their balance for AI Chat:
1. Go to Admin → Verify Top-Ups
2. See all pending requests
3. Review the transfer details:
   - **Bank**: bank name, reference number, amount in Bs
   - **USDT**: wallet address, TXID, amount
4. Verify against your bank account or blockchain explorer
5. Tap **Approve** (automatically credits balance) or **Reject** (with reason)

### Configure Exchange Rate (Global Admin)
- The system needs Bs → USD conversion rates
- Insert a record in the `exchange_rates` table in Supabase with the current rate

## Reports

### View Statistics
1. Admin → Reports
2. Filter by Sector or Cycle using the dropdowns
3. See:
   - Total activities and homes
   - Bahá'ís and sympathizers contacted
   - Expansion campaigns and prayers
   - Unique teachers

### Export
- Tap the download button in the top bar to save as CSV

## Excel .xlsx (Offline Fallback)

If the app fails or you need to record offline:
1. Admin → Excel .xlsx
2. **Download Template**: generates an Excel file with pre-filled sectors/cycles
3. The coordinator fills in the template on any computer with Excel
4. **Import from .xlsx**: when the app works again, select the file and activities are created automatically

## Tips

- **Back up the Excel template** periodically as a safety copy
- **Verify top-ups** at least once a day
- **Keep sectors and cycles updated** so members see correct options
- Each user's **diary is private** — even admins cannot see it
- The **Bs/USD exchange rate** should be updated when it changes significantly
