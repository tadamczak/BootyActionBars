# Changelog

## 0.1.0-dev.77 — 2026-12-11

- Expose complete action, pet, form, utility, profile and keybinding pages directly in BootySuite Settings, including when ActionBars is hidden from the Suite menu.
- Reuse domain settings operations with independent window controls and binding editor ownership.

## 0.1.0-dev.76 — 2026-12-11

- Restore visible, clickable appearance sections in action, pet, form and utility bar settings after the Settings migration.

## 0.1.0-dev.75 — 2026-12-11

- Preserve the native pet autocast animation's projection when resizing icons or changing their inset, without restarting its animation.

## 0.1.0-dev.74 — 2026-12-11

- Group the shared BootyActionBars preferences under General and use slimmer scrollbars in the configuration view.

## 0.1.0-dev.73 — 2026-12-09

- Retain the selected bar page when reopening configuration and remove unused navigation and section styling code.

## 0.1.0-dev.72 — 2026-12-09

- Replace configuration tabs and the nested bar list with one shared page menu; retain domain transactions and refuse navigation or close when cleanup fails.

## 0.1.0-dev.71 — 2026-12-09

- Complete settings view isolation, separate cooldown timing and effect state, and give the layout editor its own screen while preserving existing behavior and public APIs.

## 0.1.0-dev.70 — 2026-12-09

- Isolate ordinary action-bar slot data from screen input and rendering state through an explicit view API; preserve action, binding and profiler behavior.

## 0.1.0-dev.69 — 2026-12-09

- Copy raw diagnostic data without invoking source iteration callbacks, including on modern Lua adapters.

## 0.1.0-dev.68 — 2026-12-09

- Separate pet/form and utility views from their controllers, isolate rendering state and return detached diagnostic data while preserving gameplay, layouts, bindings and public product APIs.

## 0.1.0-dev.67 — 2026-12-08

- Complete feature ownership with independent controller state, explicit APIs and owner-provided layout, rendering and keybinding ports. Preserve action slots, saved profiles, commands and native restoration.

## 0.1.0-dev.66 — 2026-12-08

- Organize action bars, pet/forms, native UI ownership, keybindings, layout and appearance into feature-owned controllers and services without changing saved layouts or controls.

## 0.1.0-dev.65 — 2026-12-06

- Use BootyLib texture controls for action bars and utility artwork while preserving native failure handling. Requires BootyLib 0.2.0-dev.7 or later.

## 0.1.0-dev.64 — 2026-12-05

- Update shared UI integration. Requires BootyLib 0.2.0-dev.2 or later.

## 0.1.0-dev.63 — 2026-12-05

- Use shared BootyLib artwork and feedback for action buttons.

## 0.1.0-dev.62 — 2026-12-02

- Fit the Experience / Reputation group to its visible rows so a hidden row no longer blocks screen-edge placement.
- Reflow native row visibility changes and attached bars without polling or changing native handlers.

## 0.1.0-dev.61 — 2026-11-26

- Expose native visibility guards to BootyProfiler so All Addons can profile other callbacks without replacing those guards.

## 0.1.0-dev.60 — 2026-11-26

- Fit pet autocast corners and animation to the visible icon, including button size, inset and scale changes.
- Prevent native corner artwork spilling into adjacent buttons at zero spacing.

## 0.1.0-dev.59 — 2026-11-24

- Make Druid Prowl override form rules automatically, regardless of their row order, and restore the form bar when Prowl ends.
- Explain automatic Prowl priority in Behaviours and on its rule row.

## 0.1.0-dev.58 — 2026-11-23

- Hide counts on trinkets and other equipment, including item macros, while retaining a count of one for consumables.

## 0.1.0-dev.57 — 2026-11-21

- Show an item count of one and preserve exhausted SimpleActionSets items while moving or cancelling a drag.
- Name Druid stealth rules Prowl and recognize the client's Prowl aura icons.
- Use the native animated pet autocast model and resize its separate eligibility marker with the button.

## 0.1.0-dev.55 — 2026-10-24

- Preserve merged utility layouts when toggling the native bar, including rollback on layout failure.
- Accept coordinated parent/child frame-level shifts and resynchronize native hiding on world entry.
- Retain the last native-bar error across reload and display it under General → Show bars.

## 0.1.0-dev.54 — 2026-10-21

- Reverse Bags button order, placing the backpack last while preserving native bag actions and wrapped layouts.

## 0.1.0-dev.53 — 2026-10-21

- Capture middle and side mouse buttons anywhere on screen after selecting an action to bind.
- Release mouse capture after assignment, deselection, confirmation or cancellation; retain single-click target selection and Save/Clear/Cancel.

## 0.1.0-dev.52 — 2026-10-13

- Draw actual copies of custom border strips so clients that clamp texture coordinates no longer stretch their ends.
- Reuse repeat regions across resizing and style changes, including merged utility bars.

## 0.1.0-dev.51 — 2026-10-13

- Repeat the whole supplied border artwork along all four sides, preserving its proportions and protruding details as bars resize.
- Keep complete utility borders above their buttons; reuse eight border regions without separate center overlays.

## 0.1.0-dev.50 — 2026-10-13

- Select supplied Border 02–15 artwork and shared backgrounds for bars and button sockets, including Moon stone.
- Preserve crystal proportions as bars resize; keep utility decorations above controls and reuse their regions when switching styles.

## 0.1.0-dev.49 — 2026-10-13

- Keep extracted border rails aligned with corners at every bar size; add Fine gold rail to border choices.

## 0.1.0-dev.48 — 2026-10-12

- Place ornaments above button labels; offer mirrored Tall azure crystal sides and expanded Moon rails with repaired artwork.

## 0.1.0-dev.47 — 2026-10-12

- Use corrected ornament cutouts and fit the expanded Azure upper rail to a 600-unit default width; preserve existing style selections and position/scale settings.

## 0.1.0-dev.46 — 2026-10-12

- Select seven extracted bar border textures; add azure wings/crystals, nature heads, XP ornaments and moon with existing scale and position controls.

## 0.1.0-dev.45 — 2026-10-12

- Separate side ornament style from Left/Right visibility checkboxes, preserving older native selections.
- Turn pedestal statues inward; repair gryphon notches and the wide crystal; add upper/lower moon ornaments.

## 0.1.0-dev.44 — 2026-10-12

- Choose side, top and bottom ornaments independently: native/new gryphons, statues, lions, banners, drapery, crests and crystals.
- Scale and position each group; retain native gryphon settings, profiles and one decoration owner per merged group.
- Requires the matching BootyLib ornament assets.

## 0.1.0-dev.43 — 2026-10-11

- Add icon zoom, independent click effects and separate left/right gryphon offsets; place Unlock beside Keybindings.
- Draw one foreground decoration set per merge group; preserve native sockets and Latency artwork through merge changes.
- Fix vertical cooldown visibility and keep button text above effects; support side mouse bindings and up to120 utility columns.
- Use Appearance consistently and explain native versus inherited font choices.

## 0.1.0-dev.42 — 2026-10-10

- Combine geometry into Appearance; wrap complete label rows and group Button appearance controls.
- Add per-text colors, native empty sockets and circular button/border/hover radii.
- Match the supplied cooldown reference with outlined Friz24 above the animation; count defaults to17. Native opacity and custom indicator tint now work, and larger text has explicit geometry.

## 0.1.0-dev.40 — 2026-10-10

- Expand every scale control to 25–500%, including wide Experience/Reputation bars.
- Add independent keybinding, count and macro font sizes; restore exact stock fonts, offsets, hover and cooldown geometry with Game default buttons.
- Show long cooldowns as minutes in either seconds-precision mode; preserve geometry, merge groups and decorations when resetting skill style.

## 0.1.0-dev.39 — 2026-10-10

- Use the game's skill-button hover, checked feedback, fonts and native cooldown animation by default, without extra countdown text or project fill/outline.
- Match native unavailable/range feedback and retain authored bar geometry, merges, decorations and explicit style overrides.

## 0.1.0-dev.38 — 2026-10-09

- Add the project header and tab separators; keep bar accordions collapsed after reload.
- Group Decoration columns and font choices, indent section bodies and show effect details only when enabled.
- Use one Assign keys / Save keys button, clear guidance and click-to-deselect binding targets.
- Clarify Main page/form following and align behavior table cells.

## 0.1.0-dev.37 — 2026-10-09

- List every numbered action bar before pet/forms and utility bars in merge choices.
- Keep merged utilities attached when toggling anchors or layout editing.
- Align Latency to its visible texture and remove native Micro Menu shadow spacing.
- Apply all slider drags once on release; hiding or switching selection cancels pending changes.

## 0.1.0-dev.36 — 2026-10-09

- Use the current Booty shared-control names while retaining all dev.35 layout and unlock fixes.

## 0.1.0-dev.35 — 2026-10-09

- Keep Unlock selected across tabs, window hiding and minimization, cancelling unfinished drags.
- Restore the selected Action Bars page when its window becomes visible.
- Add bold centre grid axes and compact merge/checkbox/action rows with Copy Global Settings.
- Preserve compatibility with the currently installed shared controls.

## 0.1.0-dev.33 — 2026-10-09

- Use current Booty names for shared controls and documentation assets.

## 0.1.0-dev.32

- Smooth circular cooldown transitions with the existing atlas and one adaptive shared clock.
- Apply column dragging once on release; cancelled dragging keeps the saved layout.
- Add Top, Bottom, Left and Right merge sides for ordinary, pet, form and utility bars, saved in layout profiles.


## 0.1.0-dev.31 — 2026-10-08

- Fix overlapping Layout editing controls by moving their anchors into the accordion rows after reparenting.

## 0.1.0-dev.30 — 2026-10-08

- Give each hover effect its own color, size and rounding, and each button text its own font.
- Add cooldown colors below ten/five seconds, full seconds or one decimal, and one-second blinking above toggle icons.
- Organize settings into compact accordions and related controls; show behavior rules in a table with reorder arrows.
- Merge pet, form and native utility bars with other bars, with optional independent member appearance and clear group visibility.
- Add independently scaled native backgrounds, borders, button artwork and gryphons to special/utility bars; align Micro Menu spacing with its visible icons.

## 0.1.0-dev.29 — 2026-10-08

- Expose Main Action Bar's default page/form following in Behaviours, with an option to keep its normal slots fixed.
- Add Action Bars7–10 for all120 native slots, including their layouts, behaviors, merges, keybindings and profiles.
- Fix the cooldown texture error caused by forwarding an extra argument to the native SetTexCoord API.

## 0.1.0-dev.28 — 2026-10-08

- Remove an unused cooldown state copy while preserving the existing cooldown-number ownership flag.

## 0.1.0-dev.27 — 2026-10-07

- Merge ordinary bars under one layout while retaining their actions, keybindings and individual settings for later separation.
- Separate native stone, frame and button artwork, including independent bar and button texture scales.
- Combine Background shadow, Border shadow and Border hover effects with separate area, thickness and corner radius.
- Keep colored circular or top-to-bottom cooldown indicators inside icons, with optional colored blinking in the last three seconds.

## 0.1.0-dev.26 — 2026-10-07

- Fit complete native sockets into their own cells and draw them above button fills, preserving icon visibility.
- Use complete native socket/frame crops and tiled stone without stretched decorative strips.
- Separate Native bar background and Native button background, preserving older layout profiles.
- Add optional matching native backgrounds to Bags, Micro Menu, Latency and Keyring.

## 0.1.0-dev.25 — 2026-10-07

- Align individual native socket artwork with each button in every row and fill the gaps between slots.
- Scale native artwork independently from button size and inset.
- Anchor gryphons at the top row above buttons and add a separate Gryphon scale option.
- Arrange bar controls in up to three columns with Decoration immediately after Appearance and compact choice menus.

## 0.1.0-dev.24 — 2026-10-07

- Configure and move Experience/Reputation, Keyring, Latency, Bags and Micro Menu using their existing game controls.
- Make native-bar visibility independent of BootyActionBars, including both hidden.
- Use compact bar settings and clearer Main Action Bar, Global Settings and Pet Bar names.
- Keep the layout grid under interface elements; crop and scale native skill artwork without stretching it.
- Offer Native slot artwork independently from empty buttons; reveal empty drop targets during action dragging.
- Include utility positions and visibility in layout profiles, preserving older profiles.

## 0.1.0-dev.23 — 2026-10-07

- Restore action bar list selection on the native client.
- Keep the positioning grid above the game background while unlocked.

## 0.1.0-dev.22

- Hide native multi-action buttons independently while their BootyActionBars equivalents are visible.
- Hide native menu panels and gryphons while replacing the main bar, preserving bags, menu controls and XP.
- Restore native callbacks and artwork on Hide, OFF and Stop without overwriting later owners.
- Release every native replacement immediately after a visibility failure while keeping BootyActionBars usable.

## 0.1.0-dev.21

- Add per-bar stealth/form behaviors with ordered Add, Edit, Remove and priority controls.
- Change several visible bars to fixed source action bars together while keeping button keys and positions.
- Include behaviors in layout profiles and preserve older snapshots and unresolved form identities.
- Keep narrow settings checkbox labels and click areas inside their measured rows.

## 0.1.0-dev.20

- Customize range colors, hover effects, button borders/backgrounds and cooldown numbers per bar or through Global.
- Add optional native menu textures and left/right gryphons to each bar.
- Share countdown and range updates while needed; disable duplicate cooldown text on private BAB models.

## 0.1.0-dev.19

- Organize configuration into General, Action Bars and Keybindings with a left bar list and contextual controls.
- Add Global Layout inheritance, preserved individual overrides and complete layout profiles compatible with older profiles.
- Show or hide Action Bar 1 independently while other bars remain active; configure hidden bars without enabling them.

## 0.1.0-dev.18 — 2026-10-07

- Place the button rectangle flush against screen edges without a reserved title gap.
- Click a button before assigning a key, show both draft keys on its icon, then release its selection; Save commits and Cancel restores labels.
- Move visible bars through transparent whole-bar Unlock surfaces, with optional static grid and inert anchors for hidden bars.

## 0.1.0-dev.17 — 2026-10-07

- Show macro names by default with a separate per-bar toggle; keep labels cached during partial updates.
- Customize button size, icon inset, opacity and label size; hide empty slots while retaining edit previews.
- Stage action/pet/form key assignments with Save, Cancel and explicit conflict confirmation.
- Save, load, replace and delete complete layout profiles, with Undo load and transactional restoration.

## 0.1.0-dev.16 — 2026-10-07

- Refresh SuperMacro/CleveRoids macro icons, item counts, cooldowns and tooltips, including delayed conditional changes.
- Show target range with cached action colors; stop distance checks without a target or active ranged buttons.
- Preserve action input through pages/forms and include shared gameplay updates in scoped profiling.

## 0.1.0-dev.15 — 2026-10-06

- Keep native main and bonus action buttons hidden through stealth, forms, page changes and native exit animations.
- Refresh form icons when their active state changes.
- Preserve native keyboard dispatch and restore both button sets when native hiding ends.

## 0.1.0-dev.14 — 2026-10-06

- Use Show / Hide for bars while retaining layouts, actions and assigned keys.
- Add separate pet and form/stance bindings under BootyActionBars with pressed-key feedback.
- Hide matching native pet/form bars while BAB bars are visible; retain the hide choice across pages and stealth.

## 0.1.0-dev.13 — 2026-10-06

- Position configured pet and form bars in Edit layout even when no pet or forms are available.
- Hide these layout previews when editing ends and reuse their positions when the pet or forms return.

## 0.1.0-dev.12 — 2026-10-06

- Add optional pet and form/stance bars with native keys, tooltips, cooldowns and pet autocast controls.
- Move, scale and arrange these bars using the existing layout editor; unavailable bars hide automatically.
- Keep native pet/form buttons available and mark scoped profiler coverage as partial when these bars are configured.

## 0.1.0-dev.11 — 2026-10-06

- Show or hide each bar's title, key labels and item/charge counts independently.
- Keep hidden labels current without formatting or rewriting them until they are shown.
- Keep all bar settings reachable in shorter windows through the shared scrolling panel.

## 0.1.0-dev.10 — 2026-10-06

- Arrange each bar in 1–12 columns with adjustable spacing, including vertical bars and multiple rows.
- Preserve existing actions, bindings and saved layouts while reusing the same buttons and cooldowns.
- Reset the selected bar's position, scale, columns and spacing together.

## 0.1.0-dev.9 — 2026-10-06

- Restore left/right mouse action clicks by keeping visual press feedback independent of native click dispatch.
- Keep pending mouse releases cancelled across page changes, editing and bar suspension.

## 0.1.0-dev.8 — 2026-10-06

- Fix the native frame error when enabling action bars and when scaling, resetting or restoring a locked layout.
- Keep locked bars stationary through hidden, detached editing handles while retaining the client's required position capability.

## 0.1.0-dev.7 — 2026-10-06

- Move and scale every bar using pooled gold drag handles and selected-bar controls; save completed layouts and cancel unfinished edits on close or stop.
- Keep bar centers stable when scaling and retain user layouts while fitting changed screen/UI scale.

## 0.1.0-dev.6 — 2026-10-06

- Add five optional fixed action bars with separate bindings, pooled add/remove controls and complete cooldown profiling.

## 0.1.0-dev.5 — 2026-10-06

- Show hover and mouse/key press feedback even when an action cannot be used; cancel presses during dragging/page changes and clear feedback when disabling.

## 0.1.0-dev.4 — 2026-10-06

- Add optional reversible replacement of the twelve native main action buttons with `/bab native on|off` and a panel control.
- Restore native callbacks when disabled, hidden or stopped; reject competing bar addons, unsupported pages/forms and changed ownership.
- Follow client pages and bonus form actions for icons, cooldowns, keys, tooltips and dragging; cancel held inputs on page changes.

## 0.1.0-dev.3 — 2026-10-06

- Support the optional targeted Action Bars profile in BootyProfiler without enabling measurements during ordinary play.

## 0.1.0-dev.2 — 2026-10-05

- Add an optional slots1–12 test bar with actions, Shift dragging, native cooldowns and explicit keybindings.
- Add panel, Settings and `/bab test on|off` activation; reuse buttons and stop event work while disabled or hidden.
- Preserve existing bar frames and key assignments; dragged actions share the client's slots with other bars.

## 0.1.0-dev.1 — 2026-10-05

- Add independent preferences, named settings profiles, a window opened on demand and optional Booty Suite integration.
- Add `/bab` and `/bootyactionbars`; preserve existing action bars and keybindings during this early development build.
