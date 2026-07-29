################################################################################
# Molecule Table Module - Multi-molecule selection with per-molecule trajectory settings
################################################################################

namespace eval ::RMSDTK::MoleculeTable {
    # Widget references
    variable tableWidget ""
    variable container ""
    variable editEntry ""

    # Selection state - dict: {molid -> selected(0|1)}
    variable selection_state
    array set selection_state {}

    # Per-molecule trajectory settings - dict: {molid -> {start end step}}
    variable trajectory_settings
    array set trajectory_settings {}

    # Molecule colors - dict: {molid -> color_hex}
    variable molecule_colors
    array set molecule_colors {}

    # Track pending refresh to avoid race conditions
    variable refresh_pending ""

    # Checkbox characters (using Noto-compatible ballot box characters)
    variable checkbox_checked "\u2611"    ;# ☑ BALLOT BOX WITH CHECK
    variable checkbox_unchecked "\u2610"  ;# ☐ BALLOT BOX

    # Currently editing
    variable editing_item ""
    variable editing_column ""
    variable edit_in_progress 0

    # Create the molecule table widget
    proc create {parent} {
        variable tableWidget
        variable container
        variable checkbox_unchecked

        # Ensure theme is applied before creating widgets
        ::RMSDTK::Theme::init

        # Background color for consistency
        set bg_color "#F5F5F5"

        # Main container frame
        set container [labelframe $parent.mol_table -text " Molecules " -padx 6 -pady 6 -bg $bg_color]

        # Create treeview with tree column (#0) for checkbox images
        # Columns: molid, name, start, end, step (checkbox is now in tree column)
        set tableWidget [ttk::treeview $container.tree \
            -columns {molid name start end step} \
            -show {tree headings} \
            -selectmode none \
            -height 4]

        # Configure tree column (for checkbox text \u2610/\u2611)
        $tableWidget heading #0 -text $checkbox_unchecked -anchor center \
            -command [namespace code toggle_all_from_header]

        # Configure data column headings
        $tableWidget heading molid -text "ID" -anchor center
        $tableWidget heading name -text "Name" -anchor w
        $tableWidget heading start -text "Start" -anchor center
        $tableWidget heading end -text "End" -anchor center
        $tableWidget heading step -text "Step" -anchor center

        # Configure column widths using scaled values from theme
        set_column_widths

        # Configure color tags for molecule palette
        configure_color_tags

        # Add scrollbar
        set scrollbar [ttk::scrollbar $container.scroll -orient vertical \
            -command [list $tableWidget yview]]
        $tableWidget configure -yscrollcommand [list $scrollbar set]

        # Grid layout
        grid $tableWidget -row 0 -column 0 -sticky nsew
        grid $scrollbar -row 0 -column 1 -sticky ns

        # Configure container grid weights
        grid rowconfigure $container 0 -weight 1
        grid columnconfigure $container 0 -weight 1

        # Bind click events
        bind $tableWidget <Button-1> [namespace code {on_click %x %y}]
        bind $tableWidget <Double-1> [namespace code {on_double_click %x %y}]

        # Initialize with current molecules
        after idle [namespace code refresh_molecules]

        # Register VMD trace for molecule changes
        trace add variable ::vmd_molecule write [namespace code vmd_molecule_changed]

        return $container
    }

    # Handle single click - toggle checkbox if clicked on tree column (#0)
    proc on_click {x y} {
        variable tableWidget
        variable selection_state

        # Guard against invalid or destroyed widget
        if {$tableWidget eq "" || ![winfo exists $tableWidget]} return

        # Cancel any ongoing edit
        cancel_edit

        # Use catch to handle any widget access errors gracefully
        if {[catch {
            # Identify what was clicked
            set region [$tableWidget identify region $x $y]
            set column [$tableWidget identify column $x $y]
            set item [$tableWidget identify item $x $y]

            # Check if clicked on tree column (#0 = checkbox image)
            if {($region eq "tree" || $region eq "cell") && $column eq "#0" && $item ne ""} {
                # Get molid from the row (first value in -values)
                set values [$tableWidget item $item -values]
                set molid [lindex $values 0]

                # Toggle selection state
                if {[info exists selection_state($molid)]} {
                    set selection_state($molid) [expr {!$selection_state($molid)}]
                } else {
                    set selection_state($molid) 1
                }

                # Update display and stored selection
                update_checkbox_display
                update_stored_selection
            }
        } err]} {
            # Widget was destroyed or became invalid - silently ignore
            return
        }
    }

    # Handle double-click - edit Start/End/Step cells
    proc on_double_click {x y} {
        variable tableWidget
        variable editing_item
        variable editing_column

        # Guard against invalid or destroyed widget
        if {$tableWidget eq "" || ![winfo exists $tableWidget]} return

        # Use catch to handle any widget access errors gracefully
        if {[catch {
            set region [$tableWidget identify region $x $y]
            set column [$tableWidget identify column $x $y]
            set item [$tableWidget identify item $x $y]

            # Only allow editing Start (#3), End (#4), Step (#5) columns
            # (columns shifted since checkbox moved to tree column #0)
            if {$region eq "cell" && $item ne "" && $column in {"#3" "#4" "#5"}} {
                set editing_item $item
                set editing_column $column
                start_edit $x $y $item $column
            }
        } err]} {
            # Widget was destroyed or became invalid - silently ignore
            return
        }
    }

    # Start inline editing
    proc start_edit {x y item column} {
        variable tableWidget
        variable editEntry
        variable editing_item
        variable editing_column
        variable edit_in_progress

        # Guard against invalid widget
        if {$tableWidget eq "" || ![winfo exists $tableWidget]} return

        # Don't start new edit if one is in progress
        if {$edit_in_progress} return

        # Wrap in catch for safety
        if {[catch {
            # Verify item exists
            if {![$tableWidget exists $item]} return

            # Get current value
            # Values are: molid(0), name(1), start(2), end(3), step(4)
            set values [$tableWidget item $item -values]
            switch $column {
                "#3" { set col_idx 2; set col_name "start" }
                "#4" { set col_idx 3; set col_name "end" }
                "#5" { set col_idx 4; set col_name "step" }
                default { return }
            }
            set current_val [lindex $values $col_idx]

            # Get cell bbox
            set bbox [$tableWidget bbox $item $col_name]
            if {$bbox eq ""} return

            lassign $bbox bx by bw bh

            # Destroy any existing edit entry first
            if {$editEntry ne "" && [winfo exists $editEntry]} {
                catch {
                    bind $editEntry <Return> {}
                    bind $editEntry <Escape> {}
                    bind $editEntry <FocusOut> {}
                }
                catch {destroy $editEntry}
            }

            # Create entry widget for editing
            set editEntry [ttk::entry $tableWidget.edit -width 6 -justify center]
            $editEntry insert 0 $current_val
            $editEntry selection range 0 end

            # Position the entry over the cell
            place $editEntry -x $bx -y $by -width $bw -height $bh

            # Bind events - use after idle to avoid immediate triggering
            # Note: after idle runs in global namespace, so use fully qualified names
            bind $editEntry <Return> {after idle {::RMSDTK::MoleculeTable::finish_edit 1}}
            bind $editEntry <Escape> {after idle {::RMSDTK::MoleculeTable::finish_edit 0}}
            bind $editEntry <FocusOut> {after idle {::RMSDTK::MoleculeTable::finish_edit 1}}

            focus $editEntry
        } err]} {
            # Something went wrong - cleanup
            puts "Error starting edit: $err"
            cancel_edit
        }
    }

    # Finish editing
    proc finish_edit {save} {
        variable tableWidget
        variable editEntry
        variable editing_item
        variable editing_column
        variable trajectory_settings
        variable edit_in_progress

        # Guard against re-entry (FocusOut can trigger during destroy)
        if {$edit_in_progress} return
        set edit_in_progress 1

        # Check if entry still exists
        if {$editEntry eq "" || ![winfo exists $editEntry]} {
            set edit_in_progress 0
            set editing_item ""
            set editing_column ""
            return
        }

        # Check if tableWidget exists
        if {$tableWidget eq "" || ![winfo exists $tableWidget]} {
            set edit_in_progress 0
            cancel_edit
            return
        }

        # Get the value before any other operations
        set new_val ""
        catch {set new_val [$editEntry get]}

        # Now cancel the edit (destroy entry) before modifying treeview
        # This prevents any further events from the entry
        set saved_item $editing_item
        set saved_column $editing_column
        cancel_edit

        if {$save && $saved_item ne "" && $saved_column ne ""} {
            # Wrap treeview operations in catch
            if {[catch {
                # Verify the item still exists in the treeview
                if {![$tableWidget exists $saved_item]} {
                    puts "Warning: Item $saved_item no longer exists"
                    set edit_in_progress 0
                    return
                }

                # Validate - must be positive integer
                if {[string is integer -strict $new_val] && $new_val >= 0} {
                    # Get molid and current values
                    # Values are: molid(0), name(1), start(2), end(3), step(4)
                    set values [$tableWidget item $saved_item -values]
                    set molid [lindex $values 0]

                    # Determine column index (shifted since checkbox is now tree column)
                    switch $saved_column {
                        "#3" { set col_idx 2; set field "start" }
                        "#4" { set col_idx 3; set field "end" }
                        "#5" { set col_idx 4; set field "step" }
                        default {
                            set edit_in_progress 0
                            return
                        }
                    }

                    # Step must be at least 1
                    if {$field eq "step" && $new_val < 1} {
                        set new_val 1
                    }

                    # Update values
                    set values [lreplace $values $col_idx $col_idx $new_val]
                    $tableWidget item $saved_item -values $values

                    # Update trajectory settings
                    set start [lindex $values 2]
                    set end [lindex $values 3]
                    set step [lindex $values 4]

                    # Auto-correct: ensure start <= end
                    if {$start > $end} {
                        if {$field eq "start"} {
                            set end $start
                            set values [lreplace $values 3 3 $end]
                        } else {
                            set start $end
                            set values [lreplace $values 2 2 $start]
                        }
                        $tableWidget item $saved_item -values $values
                    }

                    set trajectory_settings($molid) [list $start $end $step]

                    puts "Updated molecule $molid: start=$start end=$end step=$step"
                }
            } err]} {
                puts "Error updating treeview: $err"
            }
        }

        set edit_in_progress 0
    }

    # Cancel editing
    proc cancel_edit {} {
        variable editEntry
        variable editing_item
        variable editing_column

        # Clear editing state first
        set editing_item ""
        set editing_column ""

        if {[winfo exists $editEntry]} {
            # Unbind events before destroying to prevent re-triggering
            catch {
                bind $editEntry <Return> {}
                bind $editEntry <Escape> {}
                bind $editEntry <FocusOut> {}
            }
            catch {destroy $editEntry}
        }
    }

    # Toggle all molecules based on header click
    proc toggle_all_from_header {} {
        variable selection_state
        variable tableWidget

        if {![winfo exists $tableWidget]} return

        # Determine current state - if any selected, deselect all; else select all
        set any_selected 0
        foreach molid [array names selection_state] {
            if {$selection_state($molid)} {
                set any_selected 1
                break
            }
        }

        if {$any_selected} {
            select_none
        } else {
            select_all
        }
    }

    # Configure color tags for the molecule palette
    proc configure_color_tags {} {
        variable tableWidget

        if {![winfo exists $tableWidget]} return

        # Get the color palette from theme
        set palette [::RMSDTK::Theme::get_molecule_palette]
        set unselected [::RMSDTK::Theme::get_unselected_color]

        # Configure a tag for each palette color (uses base Treeview font size 12)
        for {set i 0} {$i < [llength $palette]} {incr i} {
            set color [lindex $palette $i]
            $tableWidget tag configure "color_$i" -foreground $color
        }

        # Configure tag for unselected molecules
        $tableWidget tag configure "color_none" -foreground $unselected

        # Configure status tags (background indicators, no text modification)
        $tableWidget tag configure "status_running"  -background "#fff3e0"
        $tableWidget tag configure "status_computed" -background "#e8f5e9"
        $tableWidget tag configure "status_error"    -background "#ffebee"
    }

    # Assign colors to selected molecules based on selection order
    proc assign_molecule_colors {} {
        variable selection_state
        variable molecule_colors

        # Clear existing color assignments
        array unset molecule_colors *

        # Get selected molecules in sorted order
        set selected_mols [get_selected_molecules]

        # Assign colors from palette
        set color_index 0
        foreach molid $selected_mols {
            set molecule_colors($molid) [::RMSDTK::Theme::get_molecule_color $color_index]
            incr color_index
        }

        # Store colors in data manager for use by plots
        set color_dict [dict create]
        foreach molid [array names molecule_colors] {
            dict set color_dict $molid $molecule_colors($molid)
        }
        ::RMSDTK::Data::store molecule_colors $color_dict

        # Update table display
        update_checkbox_display
    }

    # Update the checkbox display in the table
    proc update_checkbox_display {} {
        variable tableWidget
        variable selection_state
        variable molecule_colors
        variable checkbox_checked
        variable checkbox_unchecked

        if {![winfo exists $tableWidget]} return

        set all_selected 1
        set any_selected 0

        foreach item [$tableWidget children {}] {
            set values [$tableWidget item $item -values]
            # molid is now at index 0 (no checkbox column in values)
            set molid [lindex $values 0]

            # Determine checkbox state and color
            if {[info exists selection_state($molid)] && $selection_state($molid)} {
                set checkbox_text $checkbox_checked
                set any_selected 1

                # Use assigned color if available
                if {[info exists molecule_colors($molid)]} {
                    set color $molecule_colors($molid)
                    set tag_name "molcolor$molid"
                    $tableWidget tag configure $tag_name -foreground $color
                } else {
                    set tag_name "color_none"
                }
            } else {
                set checkbox_text $checkbox_unchecked
                set all_selected 0
                set tag_name "color_none"
            }

            # Update the checkbox text (in tree column #0) and tags
            $tableWidget item $item -text $checkbox_text -tags [list $tag_name]
        }

        # Update header indicator based on selection state
        if {$any_selected && $all_selected} {
            $tableWidget heading #0 -text $checkbox_checked
        } else {
            $tableWidget heading #0 -text $checkbox_unchecked
        }
    }

    # Get the assigned color for a molecule
    proc get_molecule_color {molid} {
        variable molecule_colors

        if {[info exists molecule_colors($molid)]} {
            return $molecule_colors($molid)
        }
        return [::RMSDTK::Theme::get_unselected_color]
    }

    # Get all molecule colors as a dict
    proc get_all_molecule_colors {} {
        variable molecule_colors

        set result [dict create]
        foreach molid [array names molecule_colors] {
            dict set result $molid $molecule_colors($molid)
        }
        return $result
    }

    # Refresh the molecule list from VMD
    proc refresh_molecules {} {
        variable tableWidget
        variable selection_state
        variable trajectory_settings
        variable refresh_pending
        variable checkbox_unchecked

        # Cancel any pending refresh
        if {$refresh_pending ne ""} {
            after cancel $refresh_pending
            set refresh_pending ""
        }

        if {![winfo exists $tableWidget]} return

        # Cancel any ongoing edit
        cancel_edit

        # Save current selection state before clearing
        set saved_selection [array get selection_state]
        set saved_trajectory [array get trajectory_settings]

        # Clear existing items
        foreach item [$tableWidget children {}] {
            $tableWidget delete $item
        }

        # Get list of loaded molecules from VMD
        set mol_list [molinfo list]

        if {[llength $mol_list] == 0} {
            # No molecules loaded
            array unset selection_state *
            array unset trajectory_settings *
            return
        }

        # Populate table with molecules
        foreach molid $mol_list {
            set name [molinfo $molid get name]
            set nframes [molinfo $molid get numframes]

            # Truncate long names
            if {[string length $name] > 20} {
                set display_name "[string range $name 0 17]..."
            } else {
                set display_name $name
            }

            # Restore or initialize selection state
            if {[info exists selection_state($molid)]} {
                # Keep existing state
            } elseif {[dict exists $saved_selection $molid]} {
                set selection_state($molid) [dict get $saved_selection $molid]
            } else {
                # Default: only select the top molecule
                set top_mol [molinfo top]
                set selection_state($molid) [expr {$molid == $top_mol}]
            }

            # Restore or initialize trajectory settings
            if {[info exists trajectory_settings($molid)]} {
                lassign $trajectory_settings($molid) start end step
            } elseif {[dict exists $saved_trajectory $molid]} {
                lassign [dict get $saved_trajectory $molid] start end step
            } else {
                # Default: full trajectory with step 1
                set start 0
                set end [expr {$nframes - 1}]
                set step 1
                set trajectory_settings($molid) [list $start $end $step]
            }

            # Validate end frame against actual frame count
            if {$end >= $nframes} {
                set end [expr {$nframes - 1}]
                set trajectory_settings($molid) [list $start $end $step]
            }

            # Insert into treeview
            # Values: molid, name, start, end, step (checkbox is text in tree column)
            set item_id "mol_$molid"
            $tableWidget insert {} end -id $item_id \
                -values [list $molid $display_name $start $end $step] \
                -text $checkbox_unchecked \
                -tags [list color_none]
        }

        # Clean up stale entries
        foreach molid [array names selection_state] {
            if {$molid ni $mol_list} {
                unset selection_state($molid)
                catch {unset trajectory_settings($molid)}
            }
        }

        # Update the stored selection and assign colors
        update_stored_selection

        puts "Molecule table refreshed: [llength $mol_list] molecules"
    }

    # VMD callback when molecules change
    proc vmd_molecule_changed {args} {
        variable refresh_pending

        # Cancel any pending refresh to avoid race conditions
        if {$refresh_pending ne ""} {
            after cancel $refresh_pending
        }

        # Schedule new refresh
        set refresh_pending [after 100 [namespace code refresh_molecules]]
    }

    # Select all molecules
    proc select_all {} {
        variable tableWidget
        variable selection_state

        if {![winfo exists $tableWidget]} return

        foreach item [$tableWidget children {}] {
            set values [$tableWidget item $item -values]
            set molid [lindex $values 0]
            set selection_state($molid) 1
        }

        update_checkbox_display
        update_stored_selection
    }

    # Deselect all molecules
    proc select_none {} {
        variable tableWidget
        variable selection_state

        if {![winfo exists $tableWidget]} return

        foreach item [$tableWidget children {}] {
            set values [$tableWidget item $item -values]
            set molid [lindex $values 0]
            set selection_state($molid) 0
        }

        update_checkbox_display
        update_stored_selection
    }

    # Update stored selection in data manager
    proc update_stored_selection {} {
        variable selection_state

        set selected_mols {}
        foreach molid [array names selection_state] {
            if {$selection_state($molid)} {
                lappend selected_mols $molid
            }
        }

        # Sort by molid for consistent ordering
        set selected_mols [lsort -integer $selected_mols]

        # Store in data manager
        ::RMSDTK::Data::store selected_molecules $selected_mols

        # Assign colors to selected molecules and update display
        assign_molecule_colors

        puts "Selected molecules: $selected_mols"
    }

    # Get list of selected molecule IDs
    proc get_selected_molecules {} {
        variable selection_state

        set selected {}
        foreach molid [array names selection_state] {
            if {$selection_state($molid)} {
                lappend selected $molid
            }
        }

        return [lsort -integer $selected]
    }

    # Get count of selected molecules
    proc get_selected_count {} {
        return [llength [get_selected_molecules]]
    }

    # Check if a specific molecule is selected
    proc is_selected {molid} {
        variable selection_state

        if {[info exists selection_state($molid)]} {
            return $selection_state($molid)
        }
        return 0
    }

    # Get trajectory settings for a molecule
    proc get_trajectory_settings {molid} {
        variable trajectory_settings

        if {[info exists trajectory_settings($molid)]} {
            return $trajectory_settings($molid)
        }

        # Default if not found
        set nframes [molinfo $molid get numframes]
        return [list 0 [expr {$nframes - 1}] 1]
    }

    # Get trajectory settings for all selected molecules
    proc get_all_trajectory_settings {} {
        variable trajectory_settings
        variable selection_state

        set result [dict create]
        foreach molid [array names selection_state] {
            if {$selection_state($molid)} {
                if {[info exists trajectory_settings($molid)]} {
                    dict set result $molid $trajectory_settings($molid)
                } else {
                    set nframes [molinfo $molid get numframes]
                    dict set result $molid [list 0 [expr {$nframes - 1}] 1]
                }
            }
        }
        return $result
    }

    # Get molecule info for selected molecules
    proc get_selected_molecule_info {} {
        variable trajectory_settings

        set selected [get_selected_molecules]
        set info {}

        foreach molid $selected {
            dict set info $molid name [molinfo $molid get name]
            dict set info $molid frames [molinfo $molid get numframes]
            dict set info $molid atoms [molinfo $molid get numatoms]

            if {[info exists trajectory_settings($molid)]} {
                lassign $trajectory_settings($molid) start end step
                dict set info $molid start $start
                dict set info $molid end $end
                dict set info $molid step $step
            }
        }

        return $info
    }

    # Cleanup on window close
    proc cleanup {} {
        variable tableWidget
        variable container
        variable refresh_pending
        variable edit_in_progress

        # Cancel any ongoing edit
        cancel_edit

        # Cancel pending refresh
        if {$refresh_pending ne ""} {
            after cancel $refresh_pending
            set refresh_pending ""
        }

        # Remove VMD trace
        catch {
            trace remove variable ::vmd_molecule write [namespace code vmd_molecule_changed]
        }

        # Clear widget references to prevent stale access
        set tableWidget ""
        set container ""
        set edit_in_progress 0
    }

    # Check if multi-molecule mode is active (more than one molecule selected)
    proc is_multi_molecule_mode {} {
        return [expr {[get_selected_count] > 1}]
    }

    # Select only a specific molecule (used when Reference dropdown changes)
    proc select_only {molid} {
        variable tableWidget
        variable selection_state

        if {![winfo exists $tableWidget]} return

        # Clear all selections first
        foreach m [array names selection_state] {
            set selection_state($m) 0
        }

        # Select the specified molecule
        if {[info exists selection_state($molid)]} {
            set selection_state($molid) 1
        }

        update_checkbox_display
        update_stored_selection
    }

    # Validate that all selected molecules can be analyzed with current settings
    proc validate_selected_molecules {} {
        variable trajectory_settings

        set selected [get_selected_molecules]
        set errors {}

        set selString [::RMSDTK::Config::get activeSelection]

        foreach molid $selected {
            # Check if molecule still exists
            if {$molid ni [molinfo list]} {
                lappend errors "Molecule $molid no longer exists"
                continue
            }

            # Check if selection is valid for this molecule
            if {[catch {
                set sel [atomselect $molid $selString frame 0]
                set natoms [$sel num]
                $sel delete

                if {$natoms == 0} {
                    lappend errors "Molecule $molid: Selection '$selString' matches 0 atoms"
                }
            } err]} {
                lappend errors "Molecule $molid: $err"
            }

            # Validate trajectory settings
            if {[info exists trajectory_settings($molid)]} {
                lassign $trajectory_settings($molid) start end step
                set nframes [molinfo $molid get numframes]

                if {$start >= $nframes} {
                    lappend errors "Molecule $molid: Start frame ($start) >= total frames ($nframes)"
                }
                if {$end >= $nframes} {
                    lappend errors "Molecule $molid: End frame ($end) >= total frames ($nframes)"
                }
                if {$start > $end} {
                    lappend errors "Molecule $molid: Start ($start) > End ($end)"
                }
            }
        }

        return $errors
    }

    # Set status for a molecule (used during multi-molecule analysis)
    # Status can be: "running", "computed", "error"
    # Uses background color tags instead of modifying the name column
    proc set_status {molid status} {
        variable tableWidget

        if {![winfo exists $tableWidget]} return

        set item_id "mol_$molid"
        if {![$tableWidget exists $item_id]} return

        # Remove any previous status tags
        foreach tag {status_running status_computed status_error} {
            $tableWidget tag remove $tag $item_id
        }

        # Apply visual tag based on status
        switch $status {
            "running" {
                $tableWidget tag add "status_running" $item_id
            }
            "computed" {
                $tableWidget tag add "status_computed" $item_id
            }
            "error" {
                $tableWidget tag add "status_error" $item_id
            }
        }

        update idletasks
    }

    # Clear status from all molecules
    proc clear_all_status {} {
        variable tableWidget

        if {![winfo exists $tableWidget]} return

        foreach item [$tableWidget children {}] {
            foreach tag {status_running status_computed status_error} {
                $tableWidget tag remove $tag $item
            }
        }
    }

    # Set column widths using scaled values from theme
    proc set_column_widths {} {
        variable tableWidget

        if {![winfo exists $tableWidget]} return

        # Get scaled widths from theme
        set w_checkbox [::RMSDTK::Theme::get_column_width checkbox]
        set w_molid [::RMSDTK::Theme::get_column_width molid]
        set w_name [::RMSDTK::Theme::get_column_width name]
        set w_start [::RMSDTK::Theme::get_column_width start]
        set w_end [::RMSDTK::Theme::get_column_width end]
        set w_step [::RMSDTK::Theme::get_column_width step]

        # Apply widths to columns
        $tableWidget column #0 -width $w_checkbox -minwidth $w_checkbox -stretch 0 -anchor center
        $tableWidget column molid -width $w_molid -minwidth [expr {$w_molid - 5}] -stretch 0 -anchor center
        $tableWidget column name -width $w_name -minwidth [expr {$w_name / 2}] -stretch 1
        $tableWidget column start -width $w_start -minwidth [expr {$w_start - 10}] -stretch 0 -anchor center
        $tableWidget column end -width $w_end -minwidth [expr {$w_end - 10}] -stretch 0 -anchor center
        $tableWidget column step -width $w_step -minwidth [expr {$w_step - 10}] -stretch 0 -anchor center
    }

    # Refresh column widths after scale change (called from Theme::refresh_ui_scale)
    proc refresh_column_widths {} {
        variable tableWidget

        if {![winfo exists $tableWidget]} return

        set_column_widths
        update idletasks
    }
}
