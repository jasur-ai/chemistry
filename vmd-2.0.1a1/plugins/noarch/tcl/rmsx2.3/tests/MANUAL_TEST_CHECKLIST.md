# RMSX Plugin - Manual Testing Checklist

**Prerequisites:**
- VMD with Tk display (not `-dispdev text`)
- At least one molecule with multiple frames loaded (e.g., a trajectory)
- Optionally a second molecule for multi-molecule tests

---

## 1. Plugin Launch & Main Window

- [ ] **1.1** Open via Extensions > Analysis > RMSX (or `::RMSDTK::show`)
- [ ] **1.2** Window title shows "RMSX - RMSD/RMSF Analysis Toolkit v2.3"
- [ ] **1.3** Left pane shows configuration controls, right pane shows results
- [ ] **1.4** Drag the pane divider left/right - layout stays consistent
- [ ] **1.5** Resize the window - plots and controls reflow correctly
- [ ] **1.6** Status bar at bottom shows molecule info (frames, atoms)
- [ ] **1.7** Four result tabs visible: RMSD, RMSF, RMSX, Heatmap (+ Heatmap Scroll)
- [ ] **1.8** Close window, reopen - no errors, state preserved

---

## 2. Input Controls

### Molecule Selection
- [ ] **2.1** Molecule dropdown lists all loaded molecules with ID and name
- [ ] **2.2** "Self" option is available and selected by default
- [ ] **2.3** Load a new molecule in VMD - dropdown updates automatically
- [ ] **2.4** Delete a molecule in VMD - dropdown updates, selection adjusts

### Atom Selection
- [ ] **2.5** Type `protein` - green checkmark appears with atom count
- [ ] **2.6** Type `invalid_keyword!!!` - red X appears
- [ ] **2.7** Type `resname ZZZZZ` (valid syntax, 0 atoms) - warning indicator
- [ ] **2.8** Gear icon: toggle Backbone modifier - selection text updates
- [ ] **2.9** Gear icon: toggle Trace (CA only) - mutually exclusive with Backbone
- [ ] **2.10** Gear icon: toggle No Hydrogens - appends to selection
- [ ] **2.11** Check "Use separate selection for alignment" - second entry appears
- [ ] **2.12** Uncheck it - second entry hides

### Reference Frame
- [ ] **2.13** Select "Current" - uses VMD's current frame as reference
- [ ] **2.14** Select "Average" - computes average structure as reference
- [ ] **2.15** Select "Frame" - frame number entry becomes active
- [ ] **2.16** Enter a valid frame number - accepted
- [ ] **2.17** Enter a frame number beyond trajectory - auto-corrected or flagged red
- [ ] **2.18** Enter non-numeric text in frame field - rejected/flagged

### Alignment
- [ ] **2.19** Alignment checkbox is on by default
- [ ] **2.20** Gear icon next to alignment: change weight to Mass, Beta, etc.
- [ ] **2.21** Uncheck alignment - fitting is skipped (RMSD values change)

### Window Size
- [ ] **2.22** Default window size is 50
- [ ] **2.23** Change to a valid value (e.g., 25) - accepted
- [ ] **2.24** Enter 0 or negative - rejected/flagged

---

## 3. Single-Molecule Analysis

### RMSD
- [ ] **3.1** Select RMSD tab, click Run - analysis completes
- [ ] **3.2** Status bar shows "Running..." then returns to idle
- [ ] **3.3** RMSD plot appears: X = Frame, Y = RMSD (A)
- [ ] **3.4** Frame 0 RMSD is ~0 (reference frame)
- [ ] **3.5** Values are all non-negative
- [ ] **3.6** Change atom selection, re-run - plot updates with new values
- [ ] **3.7** Change reference frame mode to Average, re-run - values change
- [ ] **3.8** Disable alignment, re-run - values increase (no fitting)

### RMSF
- [ ] **3.9** Select RMSF tab, click Run - analysis completes
- [ ] **3.10** RMSF plot appears: X = Residue, Y = RMSF (A)
- [ ] **3.11** Values are all non-negative
- [ ] **3.12** Flexible regions show higher values than rigid regions
- [ ] **3.13** Change selection to `backbone`, re-run - values change

### RMSX (Windowed RMSF)
- [ ] **3.14** Select RMSX tab, set window size to a reasonable value
- [ ] **3.15** Click Run - analysis completes
- [ ] **3.16** Plot shows multiple lines (one per time window)
- [ ] **3.17** Legend shows "Window 0", "Window 1", etc.
- [ ] **3.18** Change window size, re-run - number of windows changes
- [ ] **3.19** Values are all non-negative

### Heatmap (Auto-fit)
- [ ] **3.20** Select Heatmap tab - heatmap renders from RMSX data
- [ ] **3.21** X axis = Time Window, Y axis = Residue
- [ ] **3.22** Colorbar appears on right with min/max labels
- [ ] **3.23** Resize window - heatmap rescales to fit
- [ ] **3.24** Colors correspond to RMSF values (high RMSF = hot color)

### Heatmap (Scroll)
- [ ] **3.25** Select Heatmap (Scroll) tab
- [ ] **3.26** Scrollbars appear if data exceeds canvas
- [ ] **3.27** Scroll horizontally and vertically - smooth navigation
- [ ] **3.28** Hover over cells - tooltip shows Residue, Window, RMSF value
- [ ] **3.29** Tooltip includes residue name and chain info

---

## 4. Trajectory Settings

- [ ] **4.1** Set Start frame > 0, run analysis - skips early frames
- [ ] **4.2** Set End frame < last frame, run analysis - truncates
- [ ] **4.3** Set Step > 1, run analysis - fewer data points in RMSD plot
- [ ] **4.4** Set Start > End - flagged as invalid or auto-corrected
- [ ] **4.5** Set Step = 0 - rejected

---

## 5. Multi-Molecule Analysis

### Molecule Table
- [ ] **5.1** Load 2+ molecules - molecule table appears in left pane
- [ ] **5.2** Each molecule has checkbox, ID, Name, Start, End, Step columns
- [ ] **5.3** Click checkbox to select/deselect individual molecules
- [ ] **5.4** Click header checkbox - toggles all molecules
- [ ] **5.5** Double-click Start/End/Step cells - inline editing works
- [ ] **5.6** Enter invalid values in cells - validation catches them
- [ ] **5.7** Selected molecules get color-coded rows

### Multi-RMSD
- [ ] **5.8** Select 2+ molecules, RMSD tab, click Run
- [ ] **5.9** Plot shows multiple colored traces (one per molecule)
- [ ] **5.10** Legend identifies each molecule
- [ ] **5.11** Status updates per molecule during computation
- [ ] **5.12** Table shows check/X marks per molecule when done

### Multi-RMSF
- [ ] **5.13** Select 2+ molecules, RMSF tab, click Run
- [ ] **5.14** Plot shows multiple traces per molecule
- [ ] **5.15** Legend identifies each molecule

### Multi-RMSX / Heatmap
- [ ] **5.16** Run RMSX with multiple molecules selected
- [ ] **5.17** Molecule selector dropdown appears on RMSX tab
- [ ] **5.18** Switch between molecules - plot updates from cache
- [ ] **5.19** Same dropdown on Heatmap tabs - switch between molecules

### Reference Molecule Mode
- [ ] **5.20** Set reference molecule to a specific mol (not "Self")
- [ ] **5.21** Run multi-RMSD - all molecules fit to reference molecule
- [ ] **5.22** Values differ from self-fitting mode

### Average Reference + Frame Restoration
- [ ] **5.23** Set reference mode to "Average"
- [ ] **5.24** Note coordinates of frame 0 before running
- [ ] **5.25** Run analysis - completes successfully
- [ ] **5.26** Check frame 0 coordinates - should be restored to original

---

## 6. Config Change Detection

- [ ] **6.1** Run RMSD analysis
- [ ] **6.2** Change atom selection text
- [ ] **6.3** Click Run again - dialog warns that config has changed
- [ ] **6.4** Accept or cancel the dialog
- [ ] **6.5** After re-running, no more warning until next config change

---

## 7. Export Functions

### CSV Export
- [ ] **7.1** Run RMSD, click Export > CSV - file dialog opens
- [ ] **7.2** Save file - CSV contains header and data rows
- [ ] **7.3** Verify column count matches frames
- [ ] **7.4** Run RMSF, export CSV - residue-indexed data
- [ ] **7.5** Run RMSX, export CSV - matrix format (windows x residues)
- [ ] **7.6** Run Heatmap, export CSV - matrix format
- [ ] **7.7** Export with no data computed - error message shown

### Image Export
- [ ] **7.8** Export > PNG - file dialog, saves raster image of current plot
- [ ] **7.9** Export > PostScript - saves vector PS file
- [ ] **7.10** Export > SVG - saves SVG file
- [ ] **7.11** Verify exported images match on-screen plots

### Domain RMSD CSV
- [ ] **7.12** If domain analysis is available, export domain CSV
- [ ] **7.13** File contains per-domain columns with RMSD values

---

## 8. Structure Coloring (3D Visualization)

### RMSD Coloring
- [ ] **8.1** Run RMSD, click Color > Map to User
- [ ] **8.2** In VMD: Graphics > Representations, color by User
- [ ] **8.3** Scrub through frames - colors update per-frame
- [ ] **8.4** Verify high-RMSD frames show different colors than low-RMSD

### RMSF Coloring
- [ ] **8.5** Run RMSF, click Color > Map to Beta
- [ ] **8.6** Color by Beta in VMD - residues colored by flexibility
- [ ] **8.7** Verify flexible residues have higher color values
- [ ] **8.8** Test Map to Occupancy, Map to Charge variants

### RMSX Coloring
- [ ] **8.9** Run RMSX, click Color > Map Window to Beta
- [ ] **8.10** Color by Beta - single window's RMSF values shown
- [ ] **8.11** Click Color > Map to User - per-frame window data

### Heatmap Coloring
- [ ] **8.12** Run Heatmap, click Color > Map Window to Beta
- [ ] **8.13** Click Color > Map to User fields

### Range Settings
- [ ] **8.14** Click Color > Range Settings - dialog opens
- [ ] **8.15** Set custom min/max range
- [ ] **8.16** Apply - coloring uses custom range
- [ ] **8.17** Reset to auto-detected range

### Colormap Selection (Heatmap tabs)
- [ ] **8.18** Click Color dropdown on Heatmap tab
- [ ] **8.19** Switch to Viridis - heatmap recolors
- [ ] **8.20** Switch to Heat - heatmap recolors
- [ ] **8.21** Switch to Cool - heatmap recolors
- [ ] **8.22** Switch to Grayscale - heatmap recolors
- [ ] **8.23** Switch back to Rainbow - default restored

---

## 9. Settings Dialog

- [ ] **9.1** Click Settings (gear icon) - dialog opens

### Display Tab
- [ ] **9.2** Change UI Scale to "small" - Apply - window shrinks, fonts smaller
- [ ] **9.3** Change to "large" - Apply - window grows, fonts larger
- [ ] **9.4** Change to "medium" - Apply - returns to default

### Fonts Tab
- [ ] **9.5** Change Font Family - Apply - all text updates
- [ ] **9.6** Change Base Font Size - Apply - text resizes
- [ ] **9.7** Override individual sizes (Header, Label, Small) - Apply

### Colors Tab
- [ ] **9.8** Change Table Header background color - Apply - table updates
- [ ] **9.9** Change Selected Row colors - select a molecule - verify
- [ ] **9.10** Reset to Defaults - all colors revert

### Export Tab
- [ ] **9.11** Change CSV Decimal Places (e.g., 3 to 6) - Apply
- [ ] **9.12** Export a CSV - verify decimal places match setting
- [ ] **9.13** Preview updates in real-time

---

## 10. Statistics & Comparison Dialogs

### Statistics
- [ ] **10.1** Run heatmap analysis
- [ ] **10.2** Open statistics (if accessible from menu/button)
- [ ] **10.3** Shows Data Points, Min, Max, Mean, Median, Std Dev
- [ ] **10.4** Values are reasonable and consistent with heatmap

### Window Comparison
- [ ] **10.5** Run heatmap with 3+ windows
- [ ] **10.6** Open comparison dialog
- [ ] **10.7** Select Window 1 and Window 2
- [ ] **10.8** Click Compare - side-by-side bar charts appear
- [ ] **10.9** Correlation coefficient displayed
- [ ] **10.10** Try comparing same window - correlation should be 1.0

---

## 11. Reset Functions

- [ ] **11.1** Run all analyses, then click Reset > Reset Current Tab
- [ ] **11.2** Current tab clears, other tabs retain data
- [ ] **11.3** Click Reset > Reset All Tabs
- [ ] **11.4** All tabs cleared, placeholder messages shown
- [ ] **11.5** Status bar returns to idle state

---

## 12. Edge Cases & Error Handling

- [ ] **12.1** Run analysis with a single-frame molecule - no crash, meaningful message
- [ ] **12.2** Run with selection that matches 0 atoms - error shown, no crash
- [ ] **12.3** Delete the active molecule while plugin is open - handles gracefully
- [ ] **12.4** Run with very large trajectory (1000+ frames) - completes, no hang
- [ ] **12.5** Run with very small window size (e.g., 2) - works correctly
- [ ] **12.6** Run with window size > trajectory length - handles gracefully
- [ ] **12.7** Close plugin mid-analysis (if possible) - no dangling state
- [ ] **12.8** Open two RMSX windows simultaneously (if possible) - no conflict
- [ ] **12.9** Switch molecules in VMD while plugin is open - updates correctly
- [ ] **12.10** Load molecule with no protein (e.g., water box) - selection warns

---

## 13. Domain Analysis

- [ ] **13.1** Load a multi-chain molecule
- [ ] **13.2** Run domain analysis with chain-based domains
- [ ] **13.3** Verify per-domain RMSD values differ between chains
- [ ] **13.4** Export domain CSV - file contains per-domain columns
- [ ] **13.5** Statistics show per-domain min/max/mean/median/stddev

---

## Test Completion Summary

| Section | Tests | Passed | Failed | Notes |
|---------|-------|--------|--------|-------|
| 1. Launch & Window | 8 | | | |
| 2. Input Controls | 24 | | | |
| 3. Single-Molecule | 29 | | | |
| 4. Trajectory Settings | 5 | | | |
| 5. Multi-Molecule | 26 | | | |
| 6. Config Detection | 5 | | | |
| 7. Export | 13 | | | |
| 8. Structure Coloring | 23 | | | |
| 9. Settings Dialog | 13 | | | |
| 10. Statistics & Comparison | 10 | | | |
| 11. Reset | 5 | | | |
| 12. Edge Cases | 10 | | | |
| 13. Domain Analysis | 5 | | | |
| **TOTAL** | **176** | | | |

**Tester:** _______________  **Date:** _______________  **VMD Version:** _______________
