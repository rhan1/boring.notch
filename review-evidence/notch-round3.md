# notch-round3 report
STATUS: RUNNING lane R1

## Dated log
- 2026-10-25 21:49 +08: read report and git log first; base 9c5ea38, clean wt/notch-round3. Three deliverables: R1, R2, V. Read round-2 spec and visual-review-pages skill. Work directly, no delegation, visible browser or service checks.

## R1
RUNNING
- EventListView alone resolves CalendarManager lazily on reminder action, avoiding eager CalendarService creation when displaying supplied events. CalendarView remains unchanged. ImageRenderer shows an unsupported-List placeholder; a standalone windowless NSHostingView probe also captured blank (windows=0). Added a snapshot-only native ScrollView container INSIDE the actual EventListView, reusing its unchanged eventRow, filtering, typography and colours. Normal List path remains the same. Review views instantiate EventListView, never duplicate event-row UI. Snapshot insets 10 horizontal/5 vertical, separator0.5 pt grey20%; automatic scrolling disabled for capture. This adapter is needed to satisfy the no-window rule; documented in page.md.
- Local-only fixtures and native SwiftUI rendering; preserve early launch exit and NSWindow audit. Existing EventModel memberwise initializer suffices (no EKEventStore needed).

## R2
NOT STARTED

## V
NOT STARTED
