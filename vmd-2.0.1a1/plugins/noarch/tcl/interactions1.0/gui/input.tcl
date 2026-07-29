################################################################################
# Input Panel Module
# Selection entries, cutoffs, and analysis mode configuration
################################################################################

namespace eval ::Interactions::Input {
    # Widget references
    variable container ""
    variable mol_combo ""
    variable mol_list {}
    variable selectionA_entry ""
    variable selectionA_status ""
    variable selectionB_entry ""
    variable selectionB_status ""
    variable selfMode_check ""
    variable hbondDist_spin ""
    variable hbondAngle_spin ""
    variable saltDist_spin ""
    variable contactDist_spin ""
    variable frameMode_var "current"
    variable frameStart_entry ""
    variable frameEnd_entry ""
    variable frameRange_frame ""

    # Debounce timer IDs
    variable selA_after_id ""
    variable selB_after_id ""
}

################################################################################
# Main Creation
################################################################################

proc ::Interactions::Input::create {parent} {
    variable container

    set container [ttk::frame $parent.input -padding {10 10 10 10}]

    # Create sections
    create_molecule_section $container
    create_selection_section $container
    create_cutoffs_section $container
    create_analysis_options_section $container
    create_framerange_section $container

    # Initialize bindings
    setup_bindings

    return $container
}

################################################################################
# Molecule Section
################################################################################

proc ::Interactions::Input::create_molecule_section {parent} {
    variable mol_combo

    set section [ttk::labelframe $parent.molecule -text "Molecule" -padding {8 8 8 8}]
    pack $section -fill x -pady {0 10}

    ttk::label $section.lbl -text "Molecule:" -font BodyFont
    grid $section.lbl -row 0 -column 0 -sticky w -pady {0 5}

    set mol_combo [ttk::combobox $section.combo -state readonly -font BodyFont -width 28]
    grid $mol_combo -row 0 -column 1 -sticky ew -padx {5 0} -pady {0 5}

    bind $mol_combo <<ComboboxSelected>> [namespace code on_molecule_selected]

    grid columnconfigure $section 1 -weight 1

    # Populate initially
    refresh_molecule_list
}

proc ::Interactions::Input::refresh_molecule_list {} {
    variable mol_combo
    variable mol_list

    if {$mol_combo eq "" || ![winfo exists $mol_combo]} {
        return
    }

    # Remember current selection
    set prev_molid [get_selected_molid]

    # Build list of loaded molecules
    set mol_list {}
    set display_list {}

    if {[catch {set molids [molinfo list]} err]} {
        set molids {}
    }

    foreach molid $molids {
        lappend mol_list $molid
        set name [molinfo $molid get name]
        set nframes [molinfo $molid get numframes]
        # Truncate long names
        if {[string length $name] > 25} {
            set name "[string range $name 0 22]..."
        }
        lappend display_list "$molid: $name ($nframes frames)"
    }

    $mol_combo configure -values $display_list

    # Restore previous selection if still valid, otherwise select top
    set idx -1
    if {$prev_molid >= 0} {
        set idx [lsearch -exact $mol_list $prev_molid]
    }
    if {$idx < 0 && [llength $mol_list] > 0} {
        # Select the top molecule
        if {[catch {set top [molinfo top]}]} {
            set top [lindex $mol_list 0]
        }
        set idx [lsearch -exact $mol_list $top]
        if {$idx < 0} {
            set idx 0
        }
    }

    if {$idx >= 0} {
        $mol_combo current $idx
    } else {
        $mol_combo set ""
    }
}

proc ::Interactions::Input::get_selected_molid {} {
    variable mol_combo
    variable mol_list

    if {$mol_combo eq "" || ![winfo exists $mol_combo]} {
        # Fallback: return top molecule
        if {[catch {set molid [molinfo top]}]} {
            return -1
        }
        return $molid
    }

    set idx [$mol_combo current]
    if {$idx < 0 || $idx >= [llength $mol_list]} {
        # No selection - fallback to top
        if {[catch {set molid [molinfo top]}]} {
            return -1
        }
        return $molid
    }

    return [lindex $mol_list $idx]
}

proc ::Interactions::Input::on_molecule_selected {} {
    # When user picks a different molecule, re-validate selections
    set molid [get_selected_molid]

    # If cached results exist for this molecule, load them
    if {$molid >= 0 && [::Interactions::Data::has_cached $molid]} {
        ::Interactions::Data::load_from_cache $molid
        # Refresh all displays
        catch {::Interactions::Tabs::refresh_table}
        catch {::Interactions::Plots::update_timeline}
        catch {::Interactions::Tabs::draw_pair_timeline}
        catch {::Interactions::Tabs::update_histogram}
        catch {::Interactions::Tabs::update_barplot}
        catch {::Interactions::Heatmap::draw}
        catch {::Interactions::Tabs::draw_network}
        catch {::Interactions::Tabs::draw_chord}
    }

    # Re-validate selections against the newly selected molecule
    validate_selection_a
    validate_selection_b
}

################################################################################
# Selection Section
################################################################################

proc ::Interactions::Input::create_selection_section {parent} {
    variable selectionA_entry
    variable selectionA_status
    variable selectionB_entry
    variable selectionB_status
    variable selfMode_check

    set section [ttk::labelframe $parent.selections -text "Atom Selections" -padding {8 8 8 8}]
    pack $section -fill x -pady {0 10}

    # Selection A
    ttk::label $section.labelA -text "Selection A:" -font BodyFont
    grid $section.labelA -row 0 -column 0 -sticky w -pady {0 5}

    set selA_frame [ttk::frame $section.selA_frame]
    grid $selA_frame -row 1 -column 0 -sticky ew -pady {0 5}

    set selectionA_entry [ttk::entry $selA_frame.entry -width 30 -font BodyFont]
    pack $selectionA_entry -side left -fill x -expand 1

    set selectionA_status [ttk::label $selA_frame.status -text "" -width 12 -font SmallFont]
    pack $selectionA_status -side left -padx {5 0}

    # Modifiers menu for Selection A
    ttk::menubutton $selA_frame.mod -text "\u2699" -width 3
    pack $selA_frame.mod -side left -padx {5 0}

    set modA_menu [menu $selA_frame.mod.menu -tearoff 0]
    $selA_frame.mod configure -menu $modA_menu
    $modA_menu add radiobutton -label "No modifier" -variable ::Interactions::Config::settings(selectionModifierA) -value "none" \
        -command [namespace code {validate_selection_a}]
    $modA_menu add radiobutton -label "Backbone only" -variable ::Interactions::Config::settings(selectionModifierA) -value "backbone" \
        -command [namespace code {validate_selection_a}]
    $modA_menu add radiobutton -label "Sidechain only" -variable ::Interactions::Config::settings(selectionModifierA) -value "sidechain" \
        -command [namespace code {validate_selection_a}]
    $modA_menu add radiobutton -label "Heavy atoms (no H)" -variable ::Interactions::Config::settings(selectionModifierA) -value "heavy" \
        -command [namespace code {validate_selection_a}]
    $modA_menu add radiobutton -label "CA atoms only" -variable ::Interactions::Config::settings(selectionModifierA) -value "ca" \
        -command [namespace code {validate_selection_a}]

    # Separator
    ttk::separator $section.sep1 -orient horizontal
    grid $section.sep1 -row 2 -column 0 -sticky ew -pady 10

    # Selection B
    ttk::label $section.labelB -text "Selection B:" -font BodyFont
    grid $section.labelB -row 3 -column 0 -sticky w -pady {0 5}

    set selB_frame [ttk::frame $section.selB_frame]
    grid $selB_frame -row 4 -column 0 -sticky ew -pady {0 5}

    set selectionB_entry [ttk::entry $selB_frame.entry -width 30 -font BodyFont]
    pack $selectionB_entry -side left -fill x -expand 1

    set selectionB_status [ttk::label $selB_frame.status -text "" -width 12 -font SmallFont]
    pack $selectionB_status -side left -padx {5 0}

    # Modifiers menu for Selection B
    ttk::menubutton $selB_frame.mod -text "\u2699" -width 3
    pack $selB_frame.mod -side left -padx {5 0}

    set modB_menu [menu $selB_frame.mod.menu -tearoff 0]
    $selB_frame.mod configure -menu $modB_menu
    $modB_menu add radiobutton -label "No modifier" -variable ::Interactions::Config::settings(selectionModifierB) -value "none" \
        -command [namespace code {validate_selection_b}]
    $modB_menu add radiobutton -label "Backbone only" -variable ::Interactions::Config::settings(selectionModifierB) -value "backbone" \
        -command [namespace code {validate_selection_b}]
    $modB_menu add radiobutton -label "Sidechain only" -variable ::Interactions::Config::settings(selectionModifierB) -value "sidechain" \
        -command [namespace code {validate_selection_b}]
    $modB_menu add radiobutton -label "Heavy atoms (no H)" -variable ::Interactions::Config::settings(selectionModifierB) -value "heavy" \
        -command [namespace code {validate_selection_b}]
    $modB_menu add radiobutton -label "CA atoms only" -variable ::Interactions::Config::settings(selectionModifierB) -value "ca" \
        -command [namespace code {validate_selection_b}]

    # Self mode checkbox
    set selfMode_check [ttk::checkbutton $section.self -text "Self interactions (within Selection A)" \
        -variable ::Interactions::Config::settings(selfMode) \
        -command [namespace code {on_self_mode_changed}]]
    grid $selfMode_check -row 5 -column 0 -sticky w -pady {5 0}

    # Configure grid
    grid columnconfigure $section 0 -weight 1

    # Initialize with default values (clear first to prevent accumulation on re-open)
    $selectionA_entry delete 0 end
    $selectionA_entry insert 0 [::Interactions::Config::get selectionA]
    $selectionB_entry delete 0 end
    $selectionB_entry insert 0 [::Interactions::Config::get selectionB]

    # Initial validation
    after 100 [namespace code {validate_selection_a}]
    after 100 [namespace code {validate_selection_b}]
}

################################################################################
# Cutoffs Section
################################################################################

proc ::Interactions::Input::create_cutoffs_section {parent} {
    variable hbondDist_spin
    variable hbondAngle_spin
    variable saltDist_spin
    variable contactDist_spin

    set section [ttk::labelframe $parent.cutoffs -text "Distance Cutoffs" -padding {8 8 8 8}]
    pack $section -fill x -pady {0 10}

    # H-bond distance
    ttk::label $section.hb_dist_lbl -text "H-bond distance:" -font BodyFont
    set hbondDist_spin [ttk::spinbox $section.hb_dist -from 1.0 -to 6.0 -increment 0.1 \
        -width 8 -font BodyFont -textvariable ::Interactions::Config::settings(hbondDist)]
    ttk::label $section.hb_dist_unit -text "Å" -font BodyFont

    grid $section.hb_dist_lbl -row 0 -column 0 -sticky w -pady 2
    grid $hbondDist_spin -row 0 -column 1 -sticky w -padx {10 5} -pady 2
    grid $section.hb_dist_unit -row 0 -column 2 -sticky w -pady 2

    # H-bond angle
    ttk::label $section.hb_angle_lbl -text "H-bond angle:" -font BodyFont
    set hbondAngle_spin [ttk::spinbox $section.hb_angle -from 90 -to 180 -increment 5 \
        -width 8 -font BodyFont -textvariable ::Interactions::Config::settings(hbondAngle)]
    ttk::label $section.hb_angle_unit -text "°" -font BodyFont

    grid $section.hb_angle_lbl -row 1 -column 0 -sticky w -pady 2
    grid $hbondAngle_spin -row 1 -column 1 -sticky w -padx {10 5} -pady 2
    grid $section.hb_angle_unit -row 1 -column 2 -sticky w -pady 2

    # H-bond detailed mode (show donor/acceptor atoms)
    ttk::checkbutton $section.hb_detailed -text "Detailed (show donor/acceptor)" \
        -variable ::Interactions::Config::settings(hbondDetailedMode)
    grid $section.hb_detailed -row 2 -column 0 -columnspan 3 -sticky w -pady {2 8}

    # Salt bridge distance
    ttk::label $section.salt_lbl -text "Salt bridge:" -font BodyFont
    set saltDist_spin [ttk::spinbox $section.salt -from 2.0 -to 8.0 -increment 0.1 \
        -width 8 -font BodyFont -textvariable ::Interactions::Config::settings(saltDist)]
    ttk::label $section.salt_unit -text "Å" -font BodyFont

    grid $section.salt_lbl -row 3 -column 0 -sticky w -pady 2
    grid $saltDist_spin -row 3 -column 1 -sticky w -padx {10 5} -pady 2
    grid $section.salt_unit -row 3 -column 2 -sticky w -pady 2

    # Contact distance
    ttk::label $section.contact_lbl -text "Contact:" -font BodyFont
    set contactDist_spin [ttk::spinbox $section.contact -from 2.0 -to 10.0 -increment 0.1 \
        -width 8 -font BodyFont -textvariable ::Interactions::Config::settings(contactDist)]
    ttk::label $section.contact_unit -text "Å" -font BodyFont

    grid $section.contact_lbl -row 4 -column 0 -sticky w -pady 2
    grid $contactDist_spin -row 4 -column 1 -sticky w -padx {10 5} -pady 2
    grid $section.contact_unit -row 4 -column 2 -sticky w -pady 2

    grid columnconfigure $section 0 -weight 1
}

################################################################################
# Analysis Options Section
################################################################################

proc ::Interactions::Input::create_analysis_options_section {parent} {
    set section [ttk::labelframe $parent.options -text "Analysis Options" -padding {8 8 8 8}]
    pack $section -fill x -pady {0 10}

    # Analysis type checkboxes
    ttk::checkbutton $section.hbonds -text "Hydrogen bonds" \
        -variable ::Interactions::Config::settings(showHbonds)
    grid $section.hbonds -row 0 -column 0 -sticky w -pady 2

    ttk::checkbutton $section.salt -text "Salt bridges" \
        -variable ::Interactions::Config::settings(showSalt)
    grid $section.salt -row 0 -column 1 -sticky w -pady 2

    ttk::checkbutton $section.contacts -text "Contacts" \
        -variable ::Interactions::Config::settings(showContacts)
    grid $section.contacts -row 0 -column 2 -sticky w -pady 2

    # Separator
    ttk::separator $section.sep -orient horizontal
    grid $section.sep -row 1 -column 0 -columnspan 3 -sticky ew -pady 8

    # Timing checkbox
    ttk::checkbutton $section.timing -text "Show timing info (for performance analysis)" \
        -variable ::Interactions::Config::settings(showTiming)
    grid $section.timing -row 2 -column 0 -columnspan 3 -sticky w -pady 2

    grid columnconfigure $section 0 -weight 1
    grid columnconfigure $section 1 -weight 1
    grid columnconfigure $section 2 -weight 1
}

################################################################################
# Frame Range Section
################################################################################

proc ::Interactions::Input::create_framerange_section {parent} {
    variable frameMode_var
    variable frameStart_entry
    variable frameEnd_entry
    variable frameRange_frame

    set section [ttk::labelframe $parent.frames -text "Analysis Mode" -padding {8 8 8 8}]
    pack $section -fill x -pady {0 10}

    # Current frame only
    ttk::radiobutton $section.current -text "Current frame only" \
        -variable ::Interactions::Config::settings(analysisMode) -value "current" \
        -command [namespace code {on_analysis_mode_changed}]
    grid $section.current -row 0 -column 0 -sticky w -pady 2

    # All frames
    ttk::radiobutton $section.all -text "All frames (trajectory)" \
        -variable ::Interactions::Config::settings(analysisMode) -value "all" \
        -command [namespace code {on_analysis_mode_changed}]
    grid $section.all -row 1 -column 0 -sticky w -pady 2

    # Frame range
    ttk::radiobutton $section.range -text "Frame range:" \
        -variable ::Interactions::Config::settings(analysisMode) -value "range" \
        -command [namespace code {on_analysis_mode_changed}]
    grid $section.range -row 2 -column 0 -sticky w -pady 2

    # Range entries frame
    set frameRange_frame [ttk::frame $section.range_frame]
    grid $frameRange_frame -row 3 -column 0 -sticky w -padx {20 0} -pady {0 5}

    ttk::label $frameRange_frame.start_lbl -text "Start:" -font SmallFont
    set frameStart_entry [ttk::entry $frameRange_frame.start -width 8 -font BodyFont \
        -textvariable ::Interactions::Config::settings(frameStart)]
    ttk::label $frameRange_frame.end_lbl -text "End:" -font SmallFont
    set frameEnd_entry [ttk::entry $frameRange_frame.end -width 8 -font BodyFont \
        -textvariable ::Interactions::Config::settings(frameEnd)]

    pack $frameRange_frame.start_lbl -side left
    pack $frameStart_entry -side left -padx {5 10}
    pack $frameRange_frame.end_lbl -side left
    pack $frameEnd_entry -side left -padx {5 0}

    # Info label
    ttk::label $section.info -text "(-1 = last frame)" -font SmallFont -foreground gray
    grid $section.info -row 4 -column 0 -sticky w -padx {20 0}

    grid columnconfigure $section 0 -weight 1

    # Initial state
    on_analysis_mode_changed
}

################################################################################
# Event Handlers
################################################################################

proc ::Interactions::Input::setup_bindings {} {
    variable selectionA_entry
    variable selectionB_entry

    # Selection A bindings
    bind $selectionA_entry <KeyRelease> [namespace code {mark_selection_a_dirty}]
    bind $selectionA_entry <FocusOut> [namespace code {validate_selection_a}]
    bind $selectionA_entry <Return> [namespace code {validate_selection_a}]

    # Selection B bindings
    bind $selectionB_entry <KeyRelease> [namespace code {mark_selection_b_dirty}]
    bind $selectionB_entry <FocusOut> [namespace code {validate_selection_b}]
    bind $selectionB_entry <Return> [namespace code {validate_selection_b}]
}

proc ::Interactions::Input::mark_selection_a_dirty {} {
    variable selA_after_id

    if {$selA_after_id ne ""} {
        after cancel $selA_after_id
    }
    set selA_after_id [after 500 [namespace code {validate_selection_a}]]
}

proc ::Interactions::Input::mark_selection_b_dirty {} {
    variable selB_after_id

    if {$selB_after_id ne ""} {
        after cancel $selB_after_id
    }
    set selB_after_id [after 500 [namespace code {validate_selection_b}]]
}

proc ::Interactions::Input::validate_selection_a {} {
    variable selectionA_entry
    variable selectionA_status
    variable selA_after_id

    set selA_after_id ""

    if {![winfo exists $selectionA_entry]} {
        return
    }

    set text [$selectionA_entry get]
    ::Interactions::Config::setval selectionA $text

    set seltext [::Interactions::Config::get_active_selection_a]
    set molid [get_selected_molid]
    set result [::Interactions::Validation::validate_selection $seltext $molid]

    update_status_label $selectionA_status $result
}

proc ::Interactions::Input::validate_selection_b {} {
    variable selectionB_entry
    variable selectionB_status
    variable selB_after_id

    set selB_after_id ""

    if {![winfo exists $selectionB_entry]} {
        return
    }

    # Skip validation if in self mode
    if {[::Interactions::Config::get selfMode]} {
        $selectionB_status configure -text "(using A)" -foreground gray
        return
    }

    set text [$selectionB_entry get]
    ::Interactions::Config::setval selectionB $text

    if {$text eq ""} {
        $selectionB_status configure -text "(optional)" -foreground gray
        return
    }

    set seltext [::Interactions::Config::get_active_selection_b]
    set molid [get_selected_molid]
    set result [::Interactions::Validation::validate_selection $seltext $molid]

    update_status_label $selectionB_status $result
}

proc ::Interactions::Input::update_status_label {label result} {
    set valid [dict get $result valid]
    set atoms [dict get $result atoms]
    set message [dict get $result message]

    if {!$valid} {
        $label configure -text "\u2716 Invalid" -foreground [::Interactions::Theme::get_color error]
    } elseif {$atoms == 0} {
        $label configure -text "\u26A0 0 atoms" -foreground [::Interactions::Theme::get_color warning]
    } else {
        $label configure -text "\u2714 $atoms atoms" -foreground [::Interactions::Theme::get_color success]
    }
}

proc ::Interactions::Input::on_self_mode_changed {} {
    variable selectionB_entry
    variable selectionB_status

    set selfMode [::Interactions::Config::get selfMode]

    if {$selfMode} {
        $selectionB_entry configure -state disabled
        $selectionB_status configure -text "(using A)" -foreground gray
    } else {
        $selectionB_entry configure -state normal
        validate_selection_b
    }
}

proc ::Interactions::Input::on_analysis_mode_changed {} {
    variable frameRange_frame
    variable frameStart_entry
    variable frameEnd_entry

    set mode [::Interactions::Config::get analysisMode]

    if {$mode eq "range"} {
        $frameStart_entry configure -state normal
        $frameEnd_entry configure -state normal
    } else {
        $frameStart_entry configure -state disabled
        $frameEnd_entry configure -state disabled
    }
}

################################################################################
# Refresh
################################################################################

proc ::Interactions::Input::refresh {} {
    refresh_molecule_list
    validate_selection_a
    validate_selection_b
}

puts "Interactions::Input module loaded"
