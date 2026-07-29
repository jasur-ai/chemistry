################################################################################
# Input options - Modern Layout with Regular Labelframes
################################################################################

namespace eval ::RMSDTK::Input {
    # Widget references only
    variable moleculeCombobox ""
    variable windowEntry ""
    variable windowLabel ""
    variable referenceFrameEntry ""
    variable selectionText ""
    variable selectionStatus ""
    variable current_frame_label ""

    # Alignment selection widgets
    variable alignFrame ""
    variable alignSelectionText ""
    variable alignStatus ""

    # State tracking
    variable selection_dirty 0
    variable align_selection_dirty 0

    # Background color for labelframes
    variable bg_color "#F5F5F5"

    # Widget lists for font refresh (plain Tk widgets that need manual font updates)
    variable font_widgets
    array set font_widgets {
        labels {}
        small_labels {}
        status_labels {}
        icon_labels {}
        checkbuttons {}
        radiobuttons {}
        labelframes {}
        menus {}
    }

    proc create_input_sections {parent} {
        variable bg_color
        variable font_widgets

        # Clear widget tracking lists
        array set font_widgets {
            labels {}
            small_labels {}
            status_labels {}
            icon_labels {}
            checkbuttons {}
            radiobuttons {}
            labelframes {}
            menus {}
        }

        set container [frame $parent.input_container -bg $bg_color]

        # Configure grid - 3 rows for the sections
        grid rowconfigure $container 0 -weight 0  ;# Reference
        grid rowconfigure $container 1 -weight 0  ;# Atom Selection (with modifiers)
        grid rowconfigure $container 2 -weight 1  ;# Molecule Table (expandable)
        grid columnconfigure $container 0 -weight 1
        grid columnconfigure $container 1 -weight 1

        # ROW 0: Reference section
        set ref_frame [labelframe $container.ref -text " Reference " -padx 6 -pady 6 -bg $bg_color \
            -font BodyFont]
        lappend font_widgets(labelframes) $ref_frame
        grid $ref_frame -row 0 -column 0 -columnspan 2 -sticky nsew -pady {0 6}

        variable moleculeCombobox
        variable referenceFrameEntry
        variable windowEntry
        variable windowLabel
        variable current_frame_label

        # Inner frame for molecule dropdown
        frame $ref_frame.mol_row -bg $bg_color
        pack $ref_frame.mol_row -fill x -pady {0 6}

        # Molecule dropdown
        set moleculeCombobox [ttk::combobox $ref_frame.mol_row.combo -state readonly -width 28]
        pack $moleculeCombobox -side left -fill x -expand 1
        bind $moleculeCombobox <<ComboboxSelected>> [namespace code on_molecule_selected]

        # Row 1 frame: Align + settings icon + Current + Average
        frame $ref_frame.row1 -bg $bg_color
        pack $ref_frame.row1 -fill x -pady 2

        checkbutton $ref_frame.row1.align -text "Align" \
            -variable ::RMSDTK::Config::settings(alignBeforeCalculation) \
            -bg $bg_color -activebackground $bg_color -highlightthickness 0 \
            -font BodyFont
        lappend font_widgets(checkbuttons) $ref_frame.row1.align
        pack $ref_frame.row1.align -side left -padx {0 0}

        # Align settings icon button (gear for weight options)
        set hover_bg "#cce4f7"
        if {[::RMSDTK::Icons::exists gear]} {
            set align_settings [label $ref_frame.row1.align_settings \
                -image [::RMSDTK::Icons::get gear small] \
                -bg $bg_color -cursor hand2]
        } else {
            set align_settings [label $ref_frame.row1.align_settings -text "\u2699" \
                -font BodyFont -bg $bg_color -cursor hand2]
        }
        lappend font_widgets(icon_labels) $align_settings
        pack $align_settings -side left -padx {0 12}

        # Create align weight menu
        set align_menu [menu $ref_frame.row1.align_menu -tearoff 0 -font BodyFont]
        lappend font_widgets(menus) $align_menu
        $align_menu add command -label "Alignment Weight" -state disabled -font HeaderFont
        $align_menu add separator
        $align_menu add radiobutton -label "None (unweighted)" -value "none" \
            -variable ::RMSDTK::Config::settings(alignWeight)
        $align_menu add separator
        $align_menu add radiobutton -label "Mass" -value "mass" \
            -variable ::RMSDTK::Config::settings(alignWeight)
        $align_menu add radiobutton -label "Charge" -value "charge" \
            -variable ::RMSDTK::Config::settings(alignWeight)
        $align_menu add radiobutton -label "Beta" -value "beta" \
            -variable ::RMSDTK::Config::settings(alignWeight)
        $align_menu add separator
        $align_menu add radiobutton -label "user" -value "user" \
            -variable ::RMSDTK::Config::settings(alignWeight)
        $align_menu add radiobutton -label "user2" -value "user2" \
            -variable ::RMSDTK::Config::settings(alignWeight)
        $align_menu add radiobutton -label "user3" -value "user3" \
            -variable ::RMSDTK::Config::settings(alignWeight)
        $align_menu add radiobutton -label "user4" -value "user4" \
            -variable ::RMSDTK::Config::settings(alignWeight)

        # Bind hover and click for align settings icon
        bind $align_settings <Enter> [list $align_settings configure -bg $hover_bg]
        bind $align_settings <Leave> [list $align_settings configure -bg $bg_color]
        bind $align_settings <Button-1> [list apply {{menu btn} {
            set x [winfo rootx $btn]
            set y [expr {[winfo rooty $btn] + [winfo height $btn]}]
            tk_popup $menu $x $y
        }} $align_menu $align_settings]

        radiobutton $ref_frame.row1.current -text "Current" -value "current" \
            -variable ::RMSDTK::Config::settings(referenceFrameMode) \
            -command [namespace code {update_reference_frame "current"}] \
            -bg $bg_color -activebackground $bg_color -highlightthickness 0 \
            -font BodyFont
        lappend font_widgets(radiobuttons) $ref_frame.row1.current
        pack $ref_frame.row1.current -side left -padx {0 6}

        radiobutton $ref_frame.row1.average -text "Average" -value "average" \
            -variable ::RMSDTK::Config::settings(referenceFrameMode) \
            -command [namespace code {update_reference_frame "average"}] \
            -bg $bg_color -activebackground $bg_color -highlightthickness 0 \
            -font BodyFont
        lappend font_widgets(radiobuttons) $ref_frame.row1.average
        pack $ref_frame.row1.average -side left

        # Row 2 frame: Frame + entry, Window + entry
        frame $ref_frame.row2 -bg $bg_color
        pack $ref_frame.row2 -fill x -pady {4 0}

        radiobutton $ref_frame.row2.frame -text "Frame:" -value "frame" \
            -variable ::RMSDTK::Config::settings(referenceFrameMode) \
            -command [namespace code {update_reference_frame "frame"}] \
            -bg $bg_color -activebackground $bg_color -highlightthickness 0 \
            -font BodyFont
        lappend font_widgets(radiobuttons) $ref_frame.row2.frame
        pack $ref_frame.row2.frame -side left

        set referenceFrameEntry [entry $ref_frame.row2.frame_entry -width 6 -relief groove -bg white \
            -font BodyFont]
        $referenceFrameEntry insert 0 [::RMSDTK::Config::get refFrame]
        pack $referenceFrameEntry -side left -padx {2 15}

        set windowLabel [label $ref_frame.row2.window_lbl -text "Window:" -bg $bg_color -font BodyFont]
        lappend font_widgets(labels) $windowLabel
        pack $windowLabel -side left

        set windowEntry [entry $ref_frame.row2.window_entry -width 6 -relief groove -bg white \
            -font BodyFont]
        $windowEntry insert 0 [::RMSDTK::Config::get windowStep]
        pack $windowEntry -side left -padx {2 0}

        # Bind reference frame validation
        bind $referenceFrameEntry <FocusOut> [namespace code validate_and_update_ref_frame]
        bind $referenceFrameEntry <Return> [namespace code validate_and_update_ref_frame]
        bind $referenceFrameEntry <KeyRelease> [namespace code {validate_ref_frame_preview}]

        # Bind window validation
        bind $windowEntry <FocusOut> [namespace code validate_and_update_window]
        bind $windowEntry <Return> [namespace code validate_and_update_window]

        # ROW 1: Atom Selection section
        set sel_frame [labelframe $container.sel -text " Atom Selection " -padx 6 -pady 6 -bg $bg_color \
            -font BodyFont]
        lappend font_widgets(labelframes) $sel_frame
        grid $sel_frame -row 1 -column 0 -columnspan 2 -sticky ew -pady {0 6}

        # Selection header with validation status
        frame $sel_frame.header -bg $bg_color
        pack $sel_frame.header -fill x

        label $sel_frame.header.lbl -text "Selection:" -anchor w -bg $bg_color \
            -font SmallFont
        lappend font_widgets(small_labels) $sel_frame.header.lbl
        pack $sel_frame.header.lbl -side left

        variable selectionStatus
        set selectionStatus [label $sel_frame.header.status -text "" -anchor e \
            -font SmallFont -fg #888888 -bg $bg_color]
        lappend font_widgets(status_labels) $selectionStatus
        pack $selectionStatus -side right

        # Selection entry row with wrench icon
        frame $sel_frame.entry_row -bg $bg_color
        pack $sel_frame.entry_row -fill x -pady {2 8}

        variable selectionText
        set selectionText [entry $sel_frame.entry_row.text -relief groove -bg white -font BodyFont]
        $selectionText insert 0 [::RMSDTK::Config::get selectionText]
        pack $selectionText -side left -fill x -expand 1

        # Selection modifiers gear icon
        set hover_bg "#cce4f7"
        if {[::RMSDTK::Icons::exists gear]} {
            set sel_settings [label $sel_frame.entry_row.settings \
                -image [::RMSDTK::Icons::get gear small] \
                -bg $bg_color -cursor hand2]
        } else {
            set sel_settings [label $sel_frame.entry_row.settings -text "\u2699" \
                -font BodyFont -bg $bg_color -cursor hand2]
        }
        lappend font_widgets(icon_labels) $sel_settings
        pack $sel_settings -side left -padx {6 0}

        # Create selection modifiers menu
        set sel_menu [menu $sel_frame.entry_row.sel_menu -tearoff 0 -font BodyFont]
        lappend font_widgets(menus) $sel_menu
        $sel_menu add command -label "Selection Modifiers" -state disabled -font HeaderFont
        $sel_menu add separator
        $sel_menu add checkbutton -label "Backbone" \
            -variable ::RMSDTK::Config::settings(backboneModifier) \
            -command [namespace code "selection_modifier_changed backbone"]
        $sel_menu add checkbutton -label "Trace (CA only)" \
            -variable ::RMSDTK::Config::settings(traceModifier) \
            -command [namespace code "selection_modifier_changed trace"]
        $sel_menu add separator
        $sel_menu add checkbutton -label "No Hydrogens" \
            -variable ::RMSDTK::Config::settings(noHydrogenModifier) \
            -command [namespace code "selection_modifier_changed noh"]

        # Bind hover and click for selection settings icon
        bind $sel_settings <Enter> [list $sel_settings configure -bg $hover_bg]
        bind $sel_settings <Leave> [list $sel_settings configure -bg $bg_color]
        bind $sel_settings <Button-1> [list apply {{menu btn} {
            set x [winfo rootx $btn]
            set y [expr {[winfo rooty $btn] + [winfo height $btn]}]
            tk_popup $menu $x $y
        }} $sel_menu $sel_settings]

        # Bind text changes to update config and validate
        bind $selectionText <FocusOut> [namespace code on_selection_focus_out]
        bind $selectionText <Return> [namespace code on_selection_focus_out]
        bind $selectionText <KeyRelease> [namespace code mark_selection_dirty]

        # Separator before alignment section
        frame $sel_frame.sep -height 1 -bg #cccccc
        pack $sel_frame.sep -fill x -pady {10 6}

        # Separate alignment selection option
        frame $sel_frame.align_toggle -bg $bg_color
        pack $sel_frame.align_toggle -fill x

        checkbutton $sel_frame.align_toggle.check -text "Use separate selection for alignment" \
            -variable ::RMSDTK::Config::settings(useSeparateAlignmentSelection) \
            -command [namespace code toggle_alignment_selection] \
            -bg $bg_color -activebackground $bg_color -highlightthickness 0 \
            -font SmallFont
        lappend font_widgets(checkbuttons) $sel_frame.align_toggle.check
        pack $sel_frame.align_toggle.check -side left

        # Alignment selection frame (initially hidden)
        variable alignFrame
        set alignFrame [frame $sel_frame.align_frame -bg $bg_color]

        # Alignment selection header with status
        frame $alignFrame.header -bg $bg_color
        pack $alignFrame.header -fill x -pady {4 0}

        label $alignFrame.header.lbl -text "Align on:" -anchor w -bg $bg_color \
            -font SmallFont
        lappend font_widgets(small_labels) $alignFrame.header.lbl
        pack $alignFrame.header.lbl -side left

        variable alignStatus
        set alignStatus [label $alignFrame.header.status -text "" -anchor e \
            -font SmallFont -fg #888888 -bg $bg_color]
        lappend font_widgets(status_labels) $alignStatus
        pack $alignStatus -side right

        # Alignment selection entry row with wrench icon
        frame $alignFrame.entry_row -bg $bg_color
        pack $alignFrame.entry_row -fill x -pady {2 4}

        variable alignSelectionText
        set alignSelectionText [entry $alignFrame.entry_row.text -relief groove -bg white -font BodyFont]
        $alignSelectionText insert 0 [::RMSDTK::Config::get alignmentSelection]
        pack $alignSelectionText -side left -fill x -expand 1

        # Alignment selection presets gear icon
        if {[::RMSDTK::Icons::exists gear]} {
            set align_sel_settings [label $alignFrame.entry_row.settings \
                -image [::RMSDTK::Icons::get gear small] \
                -bg $bg_color -cursor hand2]
        } else {
            set align_sel_settings [label $alignFrame.entry_row.settings -text "\u2699" \
                -font BodyFont -bg $bg_color -cursor hand2]
        }
        lappend font_widgets(icon_labels) $align_sel_settings
        pack $align_sel_settings -side left -padx {6 0}

        # Create alignment selection modifiers menu
        set align_sel_menu [menu $alignFrame.entry_row.align_menu -tearoff 0 -font BodyFont]
        lappend font_widgets(menus) $align_sel_menu
        $align_sel_menu add command -label "Selection Modifiers" -state disabled -font HeaderFont
        $align_sel_menu add separator
        $align_sel_menu add checkbutton -label "Backbone" \
            -variable ::RMSDTK::Config::settings(alignBackboneModifier) \
            -command [namespace code "align_modifier_changed backbone"]
        $align_sel_menu add checkbutton -label "Trace (CA only)" \
            -variable ::RMSDTK::Config::settings(alignTraceModifier) \
            -command [namespace code "align_modifier_changed trace"]
        $align_sel_menu add separator
        $align_sel_menu add checkbutton -label "No Hydrogens" \
            -variable ::RMSDTK::Config::settings(alignNoHydrogenModifier) \
            -command [namespace code "align_modifier_changed noh"]

        # Bind hover and click for alignment selection settings icon
        bind $align_sel_settings <Enter> [list $align_sel_settings configure -bg $hover_bg]
        bind $align_sel_settings <Leave> [list $align_sel_settings configure -bg $bg_color]
        bind $align_sel_settings <Button-1> [list apply {{menu btn} {
            set x [winfo rootx $btn]
            set y [expr {[winfo rooty $btn] + [winfo height $btn]}]
            tk_popup $menu $x $y
        }} $align_sel_menu $align_sel_settings]

        # Bind alignment selection changes
        bind $alignSelectionText <FocusOut> [namespace code on_align_selection_focus_out]
        bind $alignSelectionText <Return> [namespace code on_align_selection_focus_out]
        bind $alignSelectionText <KeyRelease> [namespace code mark_align_selection_dirty]

        # Show/hide alignment frame based on config and initialize
        if {[::RMSDTK::Config::get useSeparateAlignmentSelection]} {
            pack $alignFrame -fill x -pady {4 0} -after $sel_frame.align_toggle
            # Initialize the active alignment selection
            after 100 [namespace code update_active_alignment_selection]
        }

        # ROW 2: Molecule Selection Table (for multi-molecule analysis)
        set mol_table [::RMSDTK::MoleculeTable::create $container]
        grid $mol_table -row 2 -column 0 -columnspan 2 -sticky nsew -pady {0 0}

        # Initialize the molecule list
        refresh_molecule_list

        # Initial validation after a short delay
        after 200 [namespace code validate_selection_ui]

        return $container
    }

    # Enable or disable the Window label and entry based on active tab
    proc update_window_state {tab_type} {
        variable windowEntry
        variable windowLabel

        if {$windowEntry eq "" || ![winfo exists $windowEntry]} return

        if {$tab_type eq "wrmsd" || $tab_type eq "heatmap"} {
            $windowEntry configure -state normal -bg white
            $windowLabel configure -fg black
        } else {
            $windowEntry configure -state disabled -bg "#e8e8e8"
            $windowLabel configure -fg "#999999"
        }
    }

    # Validate and update window setting
    proc validate_and_update_window {} {
        variable windowEntry

        if {![winfo exists $windowEntry]} return

        set window_val [$windowEntry get]

        # Handle empty or invalid
        if {$window_val eq "" || ![string is integer -strict $window_val]} {
            set window_val 50
        }
        if {$window_val <= 0} {
            set window_val 1
        }

        # Update entry with corrected value
        $windowEntry delete 0 end
        $windowEntry insert 0 $window_val

        # Update configuration
        ::RMSDTK::Config::setval windowStep $window_val
    }

    # Validate reference frame
    proc validate_ref_frame_preview {} {
        variable referenceFrameEntry

        set frame [$referenceFrameEntry get]
        if {$frame eq ""} return

        if {![string is integer -strict $frame]} {
            $referenceFrameEntry configure -fg #e53935
            return
        }

        set max_frames [get_max_frames]
        if {$max_frames > 0 && ($frame < 0 || $frame >= $max_frames)} {
            $referenceFrameEntry configure -fg #e53935
        } else {
            $referenceFrameEntry configure -fg #333333
        }
    }

    # Validate and update reference frame
    proc validate_and_update_ref_frame {} {
        variable referenceFrameEntry

        set frame [$referenceFrameEntry get]

        # Handle empty
        if {$frame eq ""} {
            set frame 0
        }

        # Validate integer
        if {![string is integer -strict $frame]} {
            set frame 0
        }

        # Check bounds
        set max_frames [get_max_frames]
        if {$frame < 0} {
            set frame 0
        } elseif {$max_frames > 0 && $frame >= $max_frames} {
            set frame [expr {$max_frames - 1}]
        }

        # Update entry with corrected value
        $referenceFrameEntry delete 0 end
        $referenceFrameEntry insert 0 $frame
        $referenceFrameEntry configure -fg #333333

        # Update config if in frame mode
        if {[::RMSDTK::Config::get referenceFrameMode] eq "frame"} {
            ::RMSDTK::Config::setval refFrame $frame
        }
    }

    # Selection text management
    proc mark_selection_dirty {} {
        variable selection_dirty
        set selection_dirty 1
        after cancel [namespace code update_selection_text]
        after 500 [namespace code update_selection_text]  ;# Debounce
    }

    proc on_selection_focus_out {} {
        update_selection_text
        validate_selection_ui
    }

    proc update_selection_text {} {
        variable selectionText
        variable selection_dirty

        if {![winfo exists $selectionText]} return

        if {$selection_dirty} {
            set text [string trim [$selectionText get]]
            ::RMSDTK::Config::setval selectionText $text
            update_active_selection
            set selection_dirty 0
        }
    }

    # Validate atom selection and update UI with status
    proc validate_selection_ui {} {
        variable selectionText
        variable selectionStatus

        if {![winfo exists $selectionText]} return
        if {![winfo exists $selectionStatus]} return

        set sel_text [string trim [$selectionText get]]

        # Check if empty
        if {$sel_text eq ""} {
            $selectionStatus configure -text "\u2716 Empty" -fg #e53935
            return 0
        }

        # Get molecule ID
        set molid [get_current_molid]
        if {$molid == -1} {
            $selectionStatus configure -text "" -fg #888888
            return 0
        }

        # Try to create the selection
        if {[catch {atomselect $molid $sel_text} sel]} {
            $selectionStatus configure -text "\u2716 Invalid" -fg #e53935
            return 0
        }

        set num_atoms [$sel num]
        $sel delete

        if {$num_atoms == 0} {
            $selectionStatus configure -text "\u2716 0 atoms" -fg #ff9800
            return 0
        }

        # Success - show checkmark and atom count
        $selectionStatus configure -text "\u2714 $num_atoms atoms" -fg #4caf50
        return 1
    }

    # Get current molecule ID for validation
    proc get_current_molid {} {
        set ref_mol [::RMSDTK::Config::get referenceMolecule]

        if {$ref_mol eq "self" || $ref_mol eq ""} {
            if {[molinfo num] > 0} {
                return [molinfo top]
            }
            return -1
        }

        if {[string is integer -strict $ref_mol] && $ref_mol in [molinfo list]} {
            return $ref_mol
        }

        return -1
    }

    proc update_active_selection {} {
        variable selectionText

        if {![winfo exists $selectionText]} return

        set base_selection [string trim [$selectionText get]]
        set active_selection $base_selection

        # Get modifiers from config
        set backbone [::RMSDTK::Config::get backboneModifier]
        set trace [::RMSDTK::Config::get traceModifier]
        set noh [::RMSDTK::Config::get noHydrogenModifier]

        # Apply modifiers
        if {$backbone} {
            set active_selection "($base_selection) and backbone"
        } elseif {$trace} {
            set active_selection "($base_selection) and name CA"
        }

        if {$noh} {
            set active_selection "($active_selection) and noh"
        }

        ::RMSDTK::Config::setval activeSelection $active_selection
    }

    # Molecule/Reference selection
    proc on_molecule_selected {} {
        variable moleculeCombobox

        set selection [$moleculeCombobox get]
        if {$selection eq ""} {
            ::RMSDTK::Config::setval referenceMolecule "self"
            return
        }

        # Check if "Self" was selected
        if {$selection eq "Self"} {
            ::RMSDTK::Config::setval referenceMolecule "self"
            after idle [namespace code validate_selection_ui]
            return
        }

        # Extract molecule ID and name
        if {[regexp {^(\d+):\s*(.+)$} $selection -> molid name]} {
            # Make this the top molecule in VMD
            mol top $molid

            # Store the reference molecule ID in config
            ::RMSDTK::Config::setval referenceMolecule $molid

            # Sync the molecule table selection
            ::RMSDTK::MoleculeTable::select_only $molid

            # Re-validate selection with new molecule
            after idle [namespace code validate_selection_ui]
        }
    }

    # Simplified reference frame management - no continuous tracking
    proc update_reference_frame {mode} {
        variable referenceFrameEntry
        variable current_frame_label

        ::RMSDTK::Config::setval referenceFrameMode $mode

        switch $mode {
            "current" {
                # Just set the mode, don't track continuously
                # Frame will be captured when analysis runs
                if {[winfo exists $current_frame_label]} {
                    $current_frame_label configure -text "(will use current)"
                }
            }
            "average" {
                ::RMSDTK::Config::setval refFrame -1
                if {[winfo exists $current_frame_label]} {
                    $current_frame_label configure -text ""
                }
            }
            "frame" {
                validate_and_update_ref_frame
                if {[winfo exists $current_frame_label]} {
                    $current_frame_label configure -text ""
                }
            }
        }
    }

    proc update_specific_ref_frame {} {
        variable referenceFrameEntry

        set frame [$referenceFrameEntry get]
        if {$frame ne "" && [::RMSDTK::Config::get referenceFrameMode] eq "frame"} {
            ::RMSDTK::Config::setval refFrame $frame
        }
    }

    # Helper to get the actual reference frame at analysis time
    proc get_actual_ref_frame {} {
        variable current_frame_label

        set mode [::RMSDTK::Config::get referenceFrameMode]

        switch $mode {
            "current" {
                # Get current frame at the moment of analysis
                if {[molinfo num] > 0} {
                    set current_frame [molinfo top get frame]
                    if {[winfo exists $current_frame_label]} {
                        $current_frame_label configure -text "(using frame $current_frame)"
                    }
                    return $current_frame
                }
                return 0
            }
            "average" {
                return -1
            }
            "frame" {
                return [::RMSDTK::Config::get refFrame]
            }
            default {
                return 0
            }
        }
    }

    # Selection modifier changes
    proc selection_modifier_changed {modifier} {
        set backbone [::RMSDTK::Config::get backboneModifier]
        set trace [::RMSDTK::Config::get traceModifier]

        # Handle mutually exclusive modifiers
        if {$modifier eq "backbone" && $backbone} {
            ::RMSDTK::Config::setval traceModifier 0
        } elseif {$modifier eq "trace" && $trace} {
            ::RMSDTK::Config::setval backboneModifier 0
        }

        # Update active selection and validate
        update_active_selection
        validate_selection_ui
    }

    # =========================================================================
    # ALIGNMENT SELECTION PROCEDURES
    # =========================================================================

    # Toggle visibility of alignment selection frame
    proc toggle_alignment_selection {} {
        variable alignFrame

        if {![winfo exists $alignFrame]} return

        set enabled [::RMSDTK::Config::get useSeparateAlignmentSelection]

        if {$enabled} {
            # Show the alignment frame
            pack $alignFrame -fill x -pady {4 0} -after [winfo parent $alignFrame].align_toggle
            # Initialize the active alignment selection
            update_active_alignment_selection
            validate_align_selection_ui
        } else {
            # Hide the alignment frame
            pack forget $alignFrame
        }
    }

    # Handle focus out on alignment selection entry
    proc on_align_selection_focus_out {} {
        update_align_selection_text
        validate_align_selection_ui
    }

    # Mark alignment selection as dirty (debounced update)
    proc mark_align_selection_dirty {} {
        variable align_selection_dirty
        set align_selection_dirty 1
        after cancel [namespace code update_align_selection_text]
        after 500 [namespace code update_align_selection_text]
    }

    # Update alignment selection in config
    proc update_align_selection_text {} {
        variable alignSelectionText
        variable align_selection_dirty

        if {![winfo exists $alignSelectionText]} return

        if {$align_selection_dirty} {
            set text [string trim [$alignSelectionText get]]
            ::RMSDTK::Config::setval alignmentSelection $text
            set align_selection_dirty 0
            update_active_alignment_selection
            validate_align_selection_ui
        }
    }

    # Set alignment selection (used programmatically)
    proc set_align_selection {selection} {
        variable alignSelectionText

        if {![winfo exists $alignSelectionText]} return

        $alignSelectionText delete 0 end
        $alignSelectionText insert 0 $selection
        ::RMSDTK::Config::setval alignmentSelection $selection
        update_active_alignment_selection
        validate_align_selection_ui
    }

    # Validate alignment selection and update status indicator
    proc validate_align_selection_ui {} {
        variable alignSelectionText
        variable alignStatus

        if {![winfo exists $alignSelectionText]} return
        if {![winfo exists $alignStatus]} return

        set base_text [string trim [$alignSelectionText get]]

        # Check if empty
        if {$base_text eq ""} {
            $alignStatus configure -text "\u2716 Empty" -fg #e53935
            return 0
        }

        # Get molecule ID
        set molid [get_current_molid]
        if {$molid == -1} {
            $alignStatus configure -text "" -fg #888888
            return 0
        }

        # Use active alignment selection (with modifiers applied)
        set sel_text [::RMSDTK::Config::get activeAlignmentSelection]

        # Try to create the selection
        if {[catch {atomselect $molid $sel_text} sel]} {
            $alignStatus configure -text "\u2716 Invalid" -fg #e53935
            return 0
        }

        set num_atoms [$sel num]
        $sel delete

        if {$num_atoms == 0} {
            $alignStatus configure -text "\u2716 0 atoms" -fg #ff9800
            return 0
        }

        # Success
        $alignStatus configure -text "\u2714 $num_atoms atoms" -fg #4caf50
        return 1
    }

    # Alignment modifier changes (mutually exclusive backbone/trace)
    proc align_modifier_changed {modifier} {
        set backbone [::RMSDTK::Config::get alignBackboneModifier]
        set trace [::RMSDTK::Config::get alignTraceModifier]

        # Handle mutually exclusive modifiers
        if {$modifier eq "backbone" && $backbone} {
            ::RMSDTK::Config::setval alignTraceModifier 0
        } elseif {$modifier eq "trace" && $trace} {
            ::RMSDTK::Config::setval alignBackboneModifier 0
        }

        # Update active alignment selection and validate
        update_active_alignment_selection
        validate_align_selection_ui
    }

    # Update active alignment selection with modifiers applied
    proc update_active_alignment_selection {} {
        variable alignSelectionText

        if {![winfo exists $alignSelectionText]} return

        set base_selection [string trim [$alignSelectionText get]]
        set active_selection $base_selection

        # Get modifiers from config
        set backbone [::RMSDTK::Config::get alignBackboneModifier]
        set trace [::RMSDTK::Config::get alignTraceModifier]
        set noh [::RMSDTK::Config::get alignNoHydrogenModifier]

        # Apply modifiers
        if {$backbone} {
            set active_selection "($base_selection) and backbone"
        } elseif {$trace} {
            set active_selection "($base_selection) and name CA"
        }

        if {$noh} {
            set active_selection "($active_selection) and noh"
        }

        ::RMSDTK::Config::setval activeAlignmentSelection $active_selection
    }

    # Refresh molecule list (includes "Self" as first option)
    proc refresh_molecule_list {} {
        variable moleculeCombobox

        if {![winfo exists $moleculeCombobox]} return

        # Build molecule list with "Self" as first option
        set mol_list [list "Self"]
        foreach molid [molinfo list] {
            set name [molinfo $molid get name]
            lappend mol_list "$molid: $name"
        }

        $moleculeCombobox configure -values $mol_list

        # Get current reference molecule from config
        set current_ref [::RMSDTK::Config::get referenceMolecule]

        if {[$moleculeCombobox get] eq ""} {
            # Set initial selection based on config
            if {$current_ref eq "self"} {
                $moleculeCombobox set "Self"
            } elseif {[string is integer $current_ref] && $current_ref in [molinfo list]} {
                set name [molinfo $current_ref get name]
                $moleculeCombobox set "$current_ref: $name"
            } else {
                # Default to "Self"
                $moleculeCombobox set "Self"
            }
            on_molecule_selected
        }
    }

    # VMD trace callback
    proc molecule_list_changed {args} {
        after idle [namespace code refresh_molecule_list]
        after 100 [namespace code validate_selection_ui]
    }

    # Register VMD trace for molecule changes (must use global ::vmd_molecule)
    trace add variable ::vmd_molecule write [namespace code molecule_list_changed]

    # Cleanup procedure
    proc cleanup {} {
        # Remove molecule trace
        trace remove variable ::vmd_molecule write [namespace code molecule_list_changed]
    }

    # Flush all pending entry values to config.
    # Must be called before analysis runs, because clicking the Run button
    # (a frame with <Button-1>) does not steal focus from entries, so
    # <FocusOut> never fires and edited values remain uncommitted.
    proc commit_pending_changes {} {
        validate_and_update_window
        validate_and_update_ref_frame
        update_selection_text
        if {[::RMSDTK::Config::get useSeparateAlignmentSelection]} {
            update_align_selection_text
        }
    }

    # Helper to get max frames from selected molecules
    proc get_max_frames {} {
        if {[molinfo num] == 0} {
            return 0
        }
        return [molinfo top get numframes]
    }

    # Refresh all fonts in input widgets when scale changes
    # Called from Theme::refresh_ui_scale
    proc refresh_fonts {} {
        variable font_widgets
        variable moleculeCombobox
        variable referenceFrameEntry
        variable windowEntry
        variable selectionText
        variable alignSelectionText

        # Update labelframes
        foreach w $font_widgets(labelframes) {
            if {[winfo exists $w]} {
                catch {$w configure -font BodyFont}
            }
        }

        # Update regular labels
        foreach w $font_widgets(labels) {
            if {[winfo exists $w]} {
                catch {$w configure -font BodyFont}
            }
        }

        # Update small labels
        foreach w $font_widgets(small_labels) {
            if {[winfo exists $w]} {
                catch {$w configure -font SmallFont}
            }
        }

        # Update status labels (keep small)
        foreach w $font_widgets(status_labels) {
            if {[winfo exists $w]} {
                catch {$w configure -font SmallFont}
            }
        }

        # Update icon labels
        foreach w $font_widgets(icon_labels) {
            if {[winfo exists $w]} {
                catch {$w configure -font BodyFont}
            }
        }

        # Update checkbuttons
        foreach w $font_widgets(checkbuttons) {
            if {[winfo exists $w]} {
                catch {$w configure -font BodyFont}
            }
        }

        # Update radiobuttons
        foreach w $font_widgets(radiobuttons) {
            if {[winfo exists $w]} {
                catch {$w configure -font BodyFont}
            }
        }

        # Update menus
        foreach w $font_widgets(menus) {
            if {[winfo exists $w]} {
                catch {$w configure -font BodyFont}
            }
        }

        # Update entry widgets
        if {[winfo exists $referenceFrameEntry]} {
            catch {$referenceFrameEntry configure -font BodyFont}
        }
        if {[winfo exists $windowEntry]} {
            catch {$windowEntry configure -font BodyFont}
        }
        if {[winfo exists $selectionText]} {
            catch {$selectionText configure -font BodyFont}
        }
        if {[winfo exists $alignSelectionText]} {
            catch {$alignSelectionText configure -font BodyFont}
        }

        # Note: molecule combobox uses TCombobox style with BodyFont.
        # The dropdown listbox font is configured via option add in Theme::configure_entry_styles

        update idletasks
    }
}
