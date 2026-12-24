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
