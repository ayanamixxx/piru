# Journal Graph: implementation plan

This is a proposal, not implemented behavior. Preserve all existing modes, stored raw values, pharmacology rules, schema and backup formats.

## Smallest viable implementation

1. Add `.graph` to `JournalGrouping`, its localized display name and thumbnail; add exhaustive switch handling. Keep search forced to Days and retain legacy migration. Verify the four-item 320-point picker on small phones and accessibility sizes.
2. Add a Graph host in the Journal list, preserving the existing My Meds row. Supply `TimelineGraphView(compact: false)` with bounded, entry-derived states and markers. Compose existing graph range presets and a legend/highlight control, with chronological entries in separate rows below. Reuse shared Journal filters for the graph/list, and define an explicit date/range model; don't pretend the existing jump-to-date scroll target supplies a graph window. Check graph identity so clock ticks or filter changes do not reset gestures unnecessarily.
3. Add a collapsible **current** interaction card above the graph, independently calculated from unfiltered entries. Reuse `InteractionChecker` and existing severity/description styling and pair detail navigation. Show critical findings in the collapsed header; retain lower-priority results in the details. An initial approach is the Tools summary's active-entry plus batch-name policy, with its co-administration semantics stated and tested. Recompute on dose revisions, relevant clock ticks and foreground return, including edits and deletions. The existing summary view is a reference, not directly sufficient: it is a Tools navigation card, has private truncated results and revision-only refresh.
4. Defer shaded overlap to a follow-up until an adapter can represent repeated doses, route and missing data consistently. Existing `InteractionOverlap` is a pairwise estimated concentration window, not the checker gate; no new threshold is needed. If added, shade only where inputs are defensible, map absolute times to the graph's actual panned/zoomed viewport, clip to bounds, label it estimated and explicitly state that an endpoint does not establish safety. Keep warnings visible even with no overlap or hidden curves.

## Expected files

- Modify `Piru/Domain/JournalGrouping.swift`, `Piru/Domain/JournalModel.swift`, `Piru/Views/Journal/JournalGroupingArt.swift`, and `Piru/Views/Journal/EntryListView.swift`; adapt `JournalMenus.swift` only if four choices do not fit. Audit other exhaustive switches and migration tests. Add localized strings through existing catalog conventions.
- Create a focused `Piru/Views/Journal/JournalGraphView.swift` for host/range/legend and, if useful, `JournalInteractionCard.swift` for the unfiltered warning presentation; share existing row/detail styles where practical. Derive graph state with existing builders and cache patterns. These filenames are proposals, subject to actual target/staging membership.
- Add focused tests in `PiruTests` for grouping persistence/fallback and warning data selection/refresh. Add Android patch changes only if required by staging or unsupported UI. Avoid changing `Shared/TimelineGraphRenderer.swift` for the first milestone; overlays would require a separately reviewed renderer input and tests, mindful of its other targets.

## Milestones and acceptance

1. Mode, persistence, layout and search/jump behavior; verify existing modes unchanged.
2. Bounded horizontal graph, legend, range controls, separate entries; verify no clipped tails at window boundaries, repeated doses, unknown/unmodeled doses and performance on long journals.
3. Unfiltered live warning card: severity retained, collapsed critical visible, detail navigation, no stale result after log/edit/delete or time passage, and empty/missing-data states do not imply safety.
4. Optional overlay prototype only after comparing interaction chart and graph models. Test intervals, viewport mapping, multiple doses, persistent rules, missing PK and no-overlap cases. Do not hide warnings based on this estimate.
5. Cross-platform verification in `build-and-testing.md`; inspect accessibility labels, dynamic type, contrast and Android touch conflicts in the enclosing list.

**Unresolved:** exact graph date/range interaction and whether chronological means newest-first (existing Journal convention) or oldest-first; sensible historical data bounds; which pairs belong in a historical view versus the current card; accuracy of matching multiple doses to estimated overlap. Resolve in implementation without inventing clinical claims. Warning-card policy needs review because `checkBatch` of active names is conservative but assumes co-administration and is not equivalent to replaying prospective checks at each logged time.
