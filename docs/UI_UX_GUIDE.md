# UI and UX

DriveLedger uses native tab views, navigation stacks, lists, form switches, menu pickers, and settings. The bottom bar provides access to **Tổng quan**, **Chuyến xe**, **Thu chi**, **Báo cáo**, and **Cá nhân**. Tab roots use short Vietnamese titles. Chart labels, dates, and currency follow Vietnamese conventions.

The visual system uses indigo accents, a dark indigo profit card, adaptive system surfaces, and 20-point card corners. Income and cost colors use separate light and dark values. Color is paired with labels, amount signs, or chart categories. The dashboard keeps today's profit and gross revenue near the top, with period performance and recent activity below.

The UI UX Pro Max mobile finance and SwiftUI review informed the minimal card layout, semantic color roles, and minimum 44-point spaces for dashboard actions. Use native San Francisco text styles and SF Symbols throughout. Pin prominent buttons to saturated indigo for legible text in both appearances, and reduce the number of chart date labels at larger text sizes. [UI UX Pro Max](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill)

At accessibility text sizes, metric grids and record rows switch to one-column layouts. Native scrolling keeps content usable in narrow and short layouts. Charts provide spoken labels and values for daily series. The demo banner appears on all screens that show sample records, including detail views.

Use the supplied previews to review the demo, first launch, a dark accessibility text size, a load error, and reporting. On iPhone, verify tab hit targets, chart VoiceOver navigation, contrast, and large currency values. Confirm destructive record actions when CRUD is introduced.
