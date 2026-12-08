# MoonGazer Playback Model

**Status:** Agreed behaviour specification — Phase 1  
**Scope:** Simulation clock, playback controls, selected dates, Skip Time, lifecycle handling, and related UI behaviour.

This document records the agreed playback behaviour. It is a specification of intended behaviour; implementation and test status must be checked separately.

## 1. Authority and design priority

The user's original **“MoonGazer — Complete Proposal Before Implementation”** remains the primary source of truth. This document records the agreed clarification that Play/Pause operates on whichever playback mode is active.

Supporting specifications, recovered legacy UI details, later summaries, and implementation suggestions must not silently override the original proposal. If an implementation detail appears to conflict with it, flag the conflict for approval rather than changing the agreed behaviour.

Preserve the existing MoonGazer experience, Moon calculations, and unrelated UI. Do not introduce a broad redesign or unnecessary architecture.

## 2. Core model: two cooperating axes

Treat playback as two related dimensions:

1. **Running state:** Is simulated time advancing or frozen?
2. **Skip session:** Is an accelerated session active, with a saved origin that Stop can restore?

The user-facing model has four playback states:

| State | Clock behaviour | Skip session |
|---|---|---|
| `live` | Advances with real-world time at 1× | None |
| `livePaused` | Frozen at a selected moment | None |
| `skip` | Advances at the existing accelerated rate | Active; origin saved |
| `skipPaused` | Frozen at the current simulated moment | Active; origin saved |

A paused Skip session remains an active Skip session. Pausing must not discard or change its saved origin.

## 3. One authoritative clock

Use one authoritative `SimulationClock`, one ticker, and one source of simulated time.

The conceptual clock model uses:

- `anchorSim`: simulated date/time at the anchor
- `anchorReal`: real date/time at the anchor
- `rate`: simulated-time rate relative to real time
- `skipOrigin`: saved rollback origin for an active Skip session

Conceptual calculation:

`simulatedNow = anchorSim + (realNow - anchorReal) × rate`

Transitions must re-anchor the clock so that changing state does not cause unintended jumps.

Use the existing Skip Time acceleration factor. Do not invent or change the factor as part of this work; inspect the current implementation first.

Do not create separate competing timers for Live, Skip, or date selection.

## 4. Control responsibilities

| Control | Responsibility |
|---|---|
| Select Date | Select a historical/future moment; cancel any active Skip session and freeze at the selected moment |
| Real-World Time panel (tap) | The one reset: cancel Skip, any pause, any selected date and any offset, and return to actual current time in Live |
| Play/Pause | Freeze or resume whichever playback mode is currently active |
| Skip Time/Stop | Start an accelerated session, or end it and restore its saved origin |
| Hemisphere | Change display orientation only; never change playback |

These controls are distinct functions that cooperate when necessary.

### Play/Pause during Skip

Play/Pause is context-sensitive:

- In Live, Pause freezes normal playback.
- In Live Paused, Play resumes from the exact frozen displayed moment at 1×. It advances independently of real-world time until the user taps the Real-World Time panel.
- In Skip, Pause freezes the accelerated simulation but keeps the Skip session and its origin.
- In Skip Paused, Play resumes the accelerated simulation at the existing Skip rate.

Therefore, Play after pausing Skip resumes at the accelerated rate, not 1×. The Skip session is not cancelled by Pause.

### Skip Time and Stop

- Starting Skip Time from Live records a `FromLive` origin.
- Starting Skip Time from Live Paused records a `FromFrozen(moment)` origin.
- Stop from a `FromLive` session returns to actual current time and resumes Live.
- Stop from a `FromFrozen(moment)` session returns to that exact frozen starting moment and remains Live Paused.
- Stop must not clear a selected date.
- Pause and Play during Skip must never modify `skipOrigin`.

## 5. State transition rules

| Current state | User action | Result |
|---|---|---|
| Live | Pause | Live Paused |
| Live Paused | Play | Normal-speed playback from the frozen moment |
| Live | Skip Time | Skip, origin = FromLive |
| Live Paused | Skip Time | Skip, origin = FromFrozen(selected/frozen moment) |
| Skip | Pause | Skip Paused; preserve origin |
| Skip Paused | Play | Skip; preserve origin |
| Skip or Skip Paused | Stop | Restore saved origin according to its type |
| Any state | Select Date | Cancel Skip session; freeze at selected date/time |
| Any state | Tap Real-World Time panel | Cancel Skip session, pause, selected date and offset; return to actual current time in Live |
| Any state | Change Hemisphere | Change orientation only; playback unchanged |

Selecting a new date while Skip is active replaces the current simulation moment and discards the previous Skip session. It must not later restore the previous Skip origin.

Clearing a date while Skip is active cancels acceleration and returns to actual current date/time.

Selecting a date must never start acceleration by itself.

## 6. Selected Date behaviour

The Selected Date component owns date selection. There is no Clear Date button: the Real-World Time panel is the way back (section 6b).

- Selecting a date cancels any active Skip session and freezes the clock at the selected date/time.
- The Real-World Time panel is visible whenever a custom date is selected, and tapping it cancels Skip if necessary, clears the custom date, and resumes Live at actual current time.
- **Back to selected date** appears in the VIEWING card once time has moved on from the picked moment.
- A Skip session started from a selected/frozen date saves that date/time as its origin.
- Stopping that Skip session restores the saved date/time and remains paused.
- Do not add a separate “Back to Now” button.

A selected date and an active Skip session can coexist in the sense that the Skip session can have the selected/frozen date as its rollback origin. Selecting a *new* date during an active Skip session cancels that session.

## 6a. Time offset

A **time offset** shifts *live* time by up to ±6 hours ("what will the Moon look like later tonight?"). It is a property of live time, **not** a fifth state and not a clock modifier: a shifted clock is still `live` (or `livePaused`), still follows the real clock, and the playback table in section 2 is unchanged.

- Zero is the default and the centre of the control. The offset lives only in memory: it is zero when the app starts and is never saved.
- Live shows `real now + offset`. Pause freezes that shifted moment; Play resumes from that exact frozen moment at 1×, keeping the offset label/value. It does not jump forward to real now.
- Skip Time started from live or live-paused starts at the shifted moment. While Skip is running or paused the offset cannot be changed; it is carried through, and Stop returns to live with the same offset (or, from a live-paused origin, to the same frozen moment, still paused).
- Changing the offset while live-paused moves the frozen moment to `real now + new offset` and stays paused.
- Changing the offset during normal-speed playback moves to `real now + new offset` and keeps playing from there.
- Picking a date **clears** the offset. While a date is selected the offset cannot be changed, and the panel reset, Back to selected date and "today" in the calendar all leave it at zero.
- Changing the offset is a small step, not a jump: it does not bump the jump counter, so cached astronomy for the day is kept. Only the eclipse cache is refreshed when time moves backwards.
- The control is available only when no date is selected and no Skip session is active (`ClockState.canChangeOffset`); otherwise it is dimmed.
- Offset live time is tagged **OFFSET** in the VIEWING card instead of **LIVE**.
- The control is a normal scrolling card above the VIEWING card. It has no Skip button; Skip Time stays in the bottom bar. It only explores past and future times (slider with PAST / NOW / FUTURE marks, ← 1h / 1h → and ← 5m / 5m → buttons). The slider moves in five-minute increments. It has no reset of its own and does not repeat the device time.
- While an offset is in use, the existing REAL-WORLD TIME panel above the Moon shows the real device time and date, exactly as it does for a picked date or Skip Time. There is never a second real-world container. The viewed time and its date stay in the VIEWING card, so a shift across midnight shows the real day in the panel and the new day in VIEWING.
- The REAL-WORLD TIME panel is visible while the offset is non-zero and disappears immediately when the offset returns to zero. Moving the slider back to zero restores the normal live display. The panel remains visible for other states that are away from ordinary live time, such as a selected date, a paused clock or Skip Time.
- **Tapping the REAL-WORLD TIME panel is the one reset to the present** (section 6b).

## 6b. The one reset to the present

The REAL-WORLD TIME panel is the single, consistent way back to live time. It is tappable whenever it is on screen (a time offset, a picked date, a paused clock, Skip Time) and says so ("TAP TO RETURN TO LIVE").

- Tapping it clears the offset and any selected date, ends any Skip session or pause, and resumes Live at the actual current time, playing.
- It is implemented once, as `SimulationClockNotifier.returnToLive`. The panel and the calendar's "today" both call it. There is no separate Clear Date button or method, and nothing else resets the clock.
- It is not a new button and not a "Back to Now" control: it is the existing panel.

## 7. Background and foreground behaviour

When the app returns from the background:

- Live: recalculate from actual current time.
- Live Paused: remain frozen at the same moment.
- Skip: become Skip Paused, preserving the current simulated moment and the original Skip origin.
- Skip Paused: remain frozen, preserving the origin.

If the user resumes after backgrounding a Skip session, Play resumes accelerated playback. Stop still restores the original Skip origin.

## 8. Hemisphere behaviour

Hemisphere is a display preference only.

Changing it must not:

- reset or jump the clock;
- pause or resume playback;
- change playback speed;
- start or cancel Skip Time;
- change or clear the Skip origin;
- change the selected date.

Keep Hemisphere in the bottom control bar.

## 9. UI placement and presentation

Preserve the existing MoonGazer visual hierarchy. The Moon remains the main visual focus, and the Viewing component remains in its existing purpose and position.

- Keep Hemisphere, Play/Pause, and Skip Time/Stop in the bottom control bar.
- Do not move simulation controls into the Viewing card.
- The time offset strip is a normal scrolling card directly above the Viewing card (section 6a).
- Do not introduce an extra “MoonGazer” header strip.
- The compact Real-World Time reference is separate from the header and appears when simulated time differs from actual real-world time.
- The Real-World Time reference replaces the previous Observation Panel content/label rather than becoming another prominent card.
- Do not add a Clear Date button: the tappable Real-World Time panel is the single way back to live time.
- Do not add a “Normal Time” caption.
- Do not add a separate “Back to Now” button.
- Do not add unnecessary icons to the Real-World Time reference.
- Do not make the playback controls compete visually with the Moon.

The exact rate indicator/presentation should be reviewed against the existing UI and implementation. If a rate is shown, it must accurately reflect the active mode; do not assume a particular label or layout in advance.

## 10. Sound

Sound is independent of playback pause. Pausing or resuming the simulation must not change the user's sound setting.

## 11. Implementation principles

- One `SimulationClock` is the source of truth.
- One ticker drives simulated time.
- UI reads the simulated moment from that same clock.
- Date selection, the panel reset, Skip, Stop, and lifecycle handling all transition that same clock.
- Keep Skip origin explicit and stable until the Skip session is ended or cancelled.
- Preserve the existing Skip acceleration factor after inspecting the code.
- Avoid unrelated refactors and preserve Moon calculations and existing functionality.

## 12. Acceptance tests

### Normal playback
- Live advances at 1×.
- Pause freezes Live.
- Play from Live Paused reconnects to actual current time and resumes at 1×.

### Skip playback
- Skip from Live starts acceleration and saves a Live origin.
- Skip from Live Paused starts acceleration and saves the exact frozen origin.
- Pause during Skip freezes the current simulated moment without discarding the session or origin.
- Play during Skip Paused resumes at the accelerated rate.
- Stop from a Live-origin Skip returns to actual current time and Live.
- Stop from a frozen-origin Skip restores the exact frozen starting moment and remains paused.

### Date selection
- Selecting a date from any state cancels any active Skip session and freezes at the selected date/time.
- Selecting a new date during Skip does not later restore the previous Skip origin.
- Selecting a date never starts acceleration.
- Tapping the Real-World Time panel from any state cancels Skip and resumes at actual current time in Live.
- Stop does not clear the selected date when the Skip session began from a selected/frozen date.

### Time offset
- A new clock has no offset; offset live time ticks at `real now + offset` and is still live.
- The offset is limited to ±6 hours; nudging past a limit changes nothing.
- Pause freezes the shifted moment; Play resumes at `real now + offset`.
- Skip from an offset live clock starts at the shifted moment; pause, resume, speed changes and backgrounding keep the offset; Stop returns to live with it.
- Skip from an offset live-paused clock stops back at the same frozen moment, still paused.
- The offset cannot be changed while a date is selected or while Skip is running or paused.
- Picking a date clears the offset; the panel reset and Back to selected date never bring it back.
- Returning to live (calendar "today") drops the offset.
- Changing the offset never discards the time caches.
- Tapping the REAL-WORLD TIME panel from an offset, a paused offset, Skip from an offset, a picked date, or Skip from a picked date returns to playing live time with no offset and no selected date.
- There is no Clear Date button.
- Returning the offset slider to zero hides the REAL-WORLD TIME panel immediately; moving away from zero in either direction shows it again.
- The 5-minute nudge buttons move the offset by exactly one slider increment in either direction.

### Lifecycle
- Returning from background in Live recalculates actual current time.
- Returning in Live Paused preserves the frozen moment.
- Returning in Skip converts it to Skip Paused while preserving both current simulated moment and original Skip origin.
- Returning in Skip Paused preserves its frozen moment and origin.

### Independence and regression
- Hemisphere changes do not affect clock state, speed, selected date, or Skip origin.
- Sound setting is unchanged by playback pause/resume.
- There is one authoritative clock and no competing time sources.
- Existing Moon calculations and unrelated UI remain intact.
- Controls remain in the agreed locations and the extra header strip is not introduced.

## 13. Implementation sequence

1. Record and review this playback model before code changes.
2. Inspect the current clock, Skip acceleration factor, date selection, and lifecycle implementation.
3. Update `SimulationClock` to implement the agreed state and origin transitions.
4. Connect the existing UI controls without relocating them or redesigning unrelated UI.
5. Implement background/foreground handling.
6. Add and run transition and regression tests.
7. Review the UI against the original proposal and this document.

**Do not begin implementation by assuming the current branch already matches this specification. Inspect the actual code first.**
