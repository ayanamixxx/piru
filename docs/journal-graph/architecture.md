# Journal Graph: architecture audit

Audit of checkout `0ebd72b4`. Facts below refer to this revision; proposed behavior is explicitly marked. No feature has been implemented.

## Dependency map

```text
EntryListView (@Query doses/colors, journalGrouping preference, shared JournalFilters)
 ├─ JournalOptionsButton → JournalOptionsMenu → JournalGrouping + JournalGroupingArt
 ├─ JournalModel → derived dose data → filtered entries / day and group buckets
 ├─ MyMedsCard → MyMedsModel → InteractionChecker
 ├─ ActiveSessionManager → ActiveSubstanceState.from(entry:...)
 └─ Timeline grouping → TimelineStripBuilder / TimelineWindowModel

SessionTimelineSection → TimelineGraphView → TimelineCurveModel + TimelineGraphRenderer
InteractionCheckerView / logging / InteractionsSummaryCard → InteractionChecker
InteractionTimelineView → private InteractionTimelineModel → InteractionOverlap + PKResolver
```

## Verified Journal behavior

- `Piru/Domain/JournalGrouping.swift`: `JournalGrouping` has raw values `Days`, `Timeline`, `Grouped`; `JournalGroupKey` has substance/category. `Piru/Views/Journal/EntryListView.swift` persists the selection with app-group `@AppStorage("journalGrouping")`, default `.timeline`, and the group key separately. Search forces Days. `Piru/Data/Persistence/JournalGroupingMigration.swift` handles legacy preference migration; adding a raw value must preserve existing values and migration behavior.
- `Piru/Views/Journal/JournalMenus.swift` iterates all cases in a fixed 320-point popover, with sketches from `Piru/Views/Journal/JournalGroupingArt.swift`; four thumbnails need a compact-layout check. EntryListView switches the rendered content, maintains filters, jump-to-date and pagination, and refreshes on log revisions and a clock tick. Jump-to-date currently switches non-Timeline modes to Days; a Graph date interaction needs an explicit design.
- `Piru/Domain/JournalModel.swift` resolves and caches dose-derived information, facets and filtered entries, then builds grouping buckets. Its grouping switch has a Timeline no-bucket branch; adding a case requires exhaustive switch updates. `JournalFilters.shared` is shared with `UnifiedTimelineView`; search has independent filters. Entries are newest first; existing date selection is a scroll target, not a graph range.
- `Piru/Views/Journal/UnifiedTimelineView.swift`, `TimelineStripBuilder.swift`, `TimelineWindowModel.swift` and `Shared/Engines/TimelineWindowEvaluator.swift` implement the continuous **vertical** Journal timeline. The horizontal interactive graph is a different component, not a ready-made Journal mode.
- `MyMedsCard` is already hosted by EntryListView. `ActiveSessionManager` exposes live `activeSubstanceStates`; `Piru/Utilities/ActiveSubstanceCalculator.swift` instead computes `ActiveSubstance` body-level summaries. They are distinct types and should not be substituted for each other. `ActiveSubstanceState+Builders.swift` builds graph states from entries. The graph should include relevant historical doses whose tails reach the selected window, rather than only current active states.

## Horizontal graph and limits

`Shared/TimelineGraphView.swift` accepts `[ActiveSubstanceState]`, a `currentTime`, `compact`, optional dose/note markers, `highlighted`, `presetSpanMinutes`, and other presentation flags. In noncompact mode it owns zoom, pan and scrub state. `Shared/TimelineGraphRenderer.swift` draws from a viewport snapshot; `Shared/Engines/TimelineCurveModel.swift` supplies derived curve geometry and effect shapes. `Piru/Views/Journal/Session/SessionTimelineSection.swift` demonstrates embedding a full graph with states and markers. Thus the view can be embedded, **provided a host supplies bounded graph inputs, height, controls and legend**; it is not itself a journal data source or a complete range/filter screen. `dayBounded` clips to one day and is inappropriate for a continuous multi-day view unless intentionally selected. Presets frame a span; they do not supply calendar-date selection. Keep the graph and entries in separate rows to avoid card/curve collisions.

## Interaction flow and temporal semantics

- `Piru/Data/Services/Interactions.swift`: `InteractionChecker.check` checks a prospective name against entries, with `.warn` temporal/dose gating; `.explore` retains matched rules. `checkBatch` also checks names within the batch as co-administered, with no amounts, preserving rule severity; it merges class and PK findings. Its result has severity, pair and explanatory fields. `activeEntries(from:at:)` uses route duration, otherwise five half-lives, otherwise 24 hours; future entries also pass for backdated logging. It is not a general historical interval query.
- Before logging, `Piru/Views/QuickLog/DoseTrayViews.swift` calls `Piru/Data/Services/TrayInteractionCheck.swift` and refreshes on staged names, time, recent-entry generation and recipient. `Piru/Views/Journal/DailyDose/LogMedicationsView.swift` and `MyMedsModel.swift` also check selected names against active entries. The logging warning can link to `InteractionTimelineView(substanceA:substanceB:severity:mechanism:)`.
- After logging, `Piru/Views/Tools/Interactions/InteractionsSummaryCard.swift` queries 120 days, calls `activeEntries`, deduplicates names and calls `checkBatch(names, against: [])`, ranks findings and shows notable results, with remaining findings counted. This batch path assumes names co-administered; it does not apply the pairwise prospective temporal gate to the already logged pairs. It refreshes on dose-log revision, not an explicit elapsed-time tick. `InteractionCheckerView` uses `.explore` on selected names and offers pair detail. `SessionResolveModel` also computes session interactions. There is no equivalent persistent Journal Graph card yet.
- The `.warn` gate samples the **product of effect shapes** across potential co-occurrence and applies dose-presence and suppression rules. Persistent rules bypass both suppression gates; missing tracks remain unknown rather than suppressed. `InteractionOverlap` in `Piru/Views/Tools/Interactions/InteractionTimelineView.swift` instead samples each PK concentration at one-minute intervals, requiring both to exceed **3% of their own peak**, with a horizon based on curves ending at 5%. Its model resolves default-route PK, with a zero-order/reference-dose fallback, and its chart has its own fitting. These windows are not equivalent, and neither an overlap endpoint nor absence of a shaded interval establishes safety. The overlap helper accepts two `DoseKinetics` values, but the chart's dose matching, parameter resolution and data types are private; reuse for multi-dose historical graphs requires an adapter and a defined policy, not direct embedding of its chart.

## Cross-platform facts and open questions

Piru and Shared Swift sources are staged for Android via `android/tools/stage.py`, Skip Fuse and Android stand-ins/patches; iOS compiles the original SwiftUI. `android/patches/0002-timeline-gestures.patch` replaces unsupported gesture composition: Android drag pans, hold scrubs and double-tap zooms. Do not promise iOS pinch behavior on Android. Other graph patches touch milestone layout and Live Activity. The renderer is shared with other targets, so new required properties or platform APIs can affect widgets and Live Activities.

**Open design decisions:** define graph range/date behavior, the inclusion horizon for long tails, current versus historical warning scope, and how to represent repeated doses and unknown PK without false certainty. Existing 120-day summary query is a practical precedent, not a proven universal bound. A current warning card should clearly say it is about now even when viewing history. Graph filters must never feed its warning calculation. Assess notification of elapsed-time expiry and app foregrounding, and prevent stale async results after edits. No runtime or build validation was performed in this audit.
