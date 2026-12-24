# Financial rules

## Phase 1 operating summary

The dashboard and reports share `LedgerReporting`. Each money input is a nonnegative `Int64` count of whole Vietnamese dong. Totals use overflow-checked addition. Profit can be negative. Display uses the `vi_VN` currency format with zero fractional digits.

| Metric | Formula |
| --- | --- |
| Gross revenue | Completed trip fares + completed trip tips + standalone income |
| Operating expenses | Completed trip additional expenses + standalone expenses |
| Platform commission | Commissions on completed trips |
| Total costs | Operating expenses + platform commission |
| Operating profit | Gross revenue − total costs |
| Revenue per trip | Eligible fares and trip tips ÷ completed trips |
| Profit per trip | Period operating profit ÷ completed trips |
| Distance | Sum of recorded distances on completed trips |

Averages truncate toward zero in whole VND. Both averages are absent when a period has zero completed trips. Include only independent, genuine postings as standalone transactions. A repeated trip or transaction UUID raises a domain error before aggregation. Distance is optional. Explicit zero distance counts as recorded.

Trip activity is booked at completion time, falling back to the start time for a completed record with a missing completion timestamp. Transaction activity uses its recorded date. Vietnam calendar boundaries and half-open intervals `[start, end)` govern all reports. The seven-day period includes the current calendar day. Today and month reports use local calendar boundaries.

## Settlement in Phase 4

The current summary works from gross fare and treats commission as an operating charge once. Extend trip persistence with explicit commission settlement modes for amounts withheld from payouts and amounts paid separately. Keep payout and separate fee payment records linked to the originating trip and use them to reconcile cash receipts, cash expenses, and outstanding balances. For an incoming payout of 120,000 VND on a fare of 150,000 VND with 30,000 VND withheld, report 150,000 VND of gross revenue, 30,000 VND of commission, and 120,000 VND of cash received when paid. For commission paid separately, post the actual cash outflow at payment time and use the same 30,000 VND commission charge for profit.

Cash flow, outstanding payments, vehicle depreciation, recurring fixed cost configuration, and structured category reporting are later phases. Display any applicable depreciation and recurring-cost inclusions in the report before introducing them.

## Write validation

Trip edits accept whole VND with optional Vietnamese thousands separators (`150000` or `150.000`), reject fractional/negative input, and check per-trip sums. Before a user trip save, `LedgerReporting.allTimeSummary()` checks the proposed snapshot with the same completed-trip rules and checked totals, without generating an unbounded daily report. A rejected validation leaves the existing store unchanged. This does not change report booking dates or interval boundaries.

## Phase 4 cash and settlement contract

Profit remains accrual-based using the formulas above. Standalone transactions are genuine cash postings on their recorded dates; never enter a trip payout or its commission again as a standalone transaction. Trip inline additional expenses represent costs already paid at completion. Categories classify independent transactions without introducing additional postings.

Trip settlement terms explicitly select commission withheld from payout or paid separately. Existing trips without terms default to separate commission settlement; receipt is never assumed from completion alone. Payout and separate-commission payment events have their own stable UUIDs, actual dates and originating trip UUID. Only completed trips accept payment events.

Withheld mode expects fare + tip - commission as payout and disallows separate commission payments; commission may not exceed fare + tip in this mode. Separate mode expects the full fare + tip as payout and tracks commission payments separately. Partial payments are supported, overpayments are rejected, and changing a trip or its terms must preserve all existing payment constraints. Deleting a trip deletes its terms and payment events atomically.

Cash received is independent income plus dated trip payout events. Cash spent is independent expenses, completed-trip inline expenses and dated separate-commission payments. Withheld commission reduces the payout expectation and is not counted again as cash spent. Outstanding receivables and unpaid separate commissions are computed for completed trips and payment events before the selected report's end boundary. All totals use checked Int64 arithmetic and half-open periods. These reports exclude depreciation and recurring fixed costs until explicitly configured in a later phase.

## Expanded reports and analytics

Calendar presets include today, yesterday, the last seven days including today, the current Monday-based week, this month, last month and this year. Prior-period comparisons use the complete immediately preceding calendar period. Custom date ranges include the selected final day by converting it to the next Vietnam midnight, keeping the underlying interval half-open; they are capped at 3,660 days for bounded rendering. Signed profit deltas use checked subtraction and are unavailable if the difference cannot fit in Int64.

Platform breakdowns contain completed-trip fare and tips only. Category breakdowns contain independent transactions only; their totals reconcile with the corresponding parts of the overall report. Daily chart buckets are used up to 31 days, weekly buckets up to 366 days and monthly buckets beyond that. Chart bucket additions are checked, reconcile to the report totals and retain year-specific identities across multi-year ranges.

## Vehicle costs

Vehicle expenses and maintenance costs each create one independent expense transaction. A maintenance record carries only odometer/notes and points to that transaction UUID; its cost is never added a second time. Per-vehicle reports include only trips and independent transactions assigned to that vehicle, plus payment events linked to those trips. Global reports continue to include unassigned records. Archiving a vehicle never removes financial history. Depreciation and unconfigured recurring fixed costs remain excluded and are labeled in the report.
