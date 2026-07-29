################################################################################
# Table Tab Module
# Displays interaction results in a sortable table
################################################################################

namespace eval ::Interactions::Tabs {
    variable table_tree ""
    variable table_frame ""
    variable current_sort_column "persistence"
    variable current_sort_direction "decreasing"
}

################################################################################
# Tab Creation
################################################################################

proc ::Interactions::Tabs::create_table_tab {notebook} {
    variable table_tree
    variable table_frame

    set tab [ttk::frame $notebook.table -padding 0]
    $notebook add $tab -text "Table"

    grid rowconfigure $tab 0 -weight 1
    grid columnconfigure $tab 0 -weight 1

    # Create frame for treeview and scrollbars
    set table_frame [ttk::frame $tab.frame]
    grid $table_frame -row 0 -column 0 -sticky nsew -padx 5 -pady 5

    grid rowconfigure $table_frame 0 -weight 1
    grid columnconfigure $table_frame 0 -weight 1

    # Create treeview with extended columns for temporal stats
    set table_tree [ttk::treeview $table_frame.tree \
        -columns {type resA chainA resB chainB persistence first last longest pattern} \
        -show headings -selectmode extended]

    # Configure columns
    $table_tree heading type -text "Type" \
        -command [list ::Interactions::Tabs::sort_table type]
    $table_tree heading resA -text "Residue A" \
        -command [list ::Interactions::Tabs::sort_table resA]
    $table_tree heading chainA -text "Chain A" \
        -command [list ::Interactions::Tabs::sort_table chainA]
    $table_tree heading resB -text "Residue B" \
        -command [list ::Interactions::Tabs::sort_table resB]
    $table_tree heading chainB -text "Chain B" \
        -command [list ::Interactions::Tabs::sort_table chainB]
    $table_tree heading persistence -text "Pers. (%)" \
        -command [list ::Interactions::Tabs::sort_table persistence]
    $table_tree heading first -text "First" \
        -command [list ::Interactions::Tabs::sort_table first]
    $table_tree heading last -text "Last" \
        -command [list ::Interactions::Tabs::sort_table last]
    $table_tree heading longest -text "Longest" \
        -command [list ::Interactions::Tabs::sort_table longest]
    $table_tree heading pattern -text "Pattern" \
        -command [list ::Interactions::Tabs::sort_table pattern]

    $table_tree column type -width 80 -anchor center
    $table_tree column resA -width 90 -anchor w
    $table_tree column chainA -width 50 -anchor center
    $table_tree column resB -width 90 -anchor w
    $table_tree column chainB -width 50 -anchor center
    $table_tree column persistence -width 65 -anchor center
    $table_tree column first -width 50 -anchor center
    $table_tree column last -width 50 -anchor center
    $table_tree column longest -width 55 -anchor center
    $table_tree column pattern -width 100 -anchor w

    # Scrollbars
    set vsb [ttk::scrollbar $table_frame.vsb -orient vertical \
        -command "$table_tree yview"]
    set hsb [ttk::scrollbar $table_frame.hsb -orient horizontal \
        -command "$table_tree xview"]

    $table_tree configure -yscrollcommand "$vsb set" -xscrollcommand "$hsb set"

    grid $table_tree -row 0 -column 0 -sticky nsew
    grid $vsb -row 0 -column 1 -sticky ns
    grid $hsb -row 1 -column 0 -sticky ew

    # Bind double-click to zoom to interaction
    bind $table_tree <Double-1> [list ::Interactions::Tabs::on_table_double_click]

    # Context menu
    set context_menu [menu $table_tree.context -tearoff 0]
    $context_menu add command -label "Zoom to interaction" \
        -command [list ::Interactions::Tabs::zoom_to_selection]
    $context_menu add command -label "Show in VMD" \
        -command [list ::Interactions::Tabs::highlight_in_vmd]
    $context_menu add separator
    $context_menu add command -label "View Pair Timeline" \
        -command [list ::Interactions::Tabs::view_pair_timeline_from_table]
    $context_menu add separator
    $context_menu add command -label "Copy to clipboard" \
        -command [list ::Interactions::Tabs::copy_selection]

    bind $table_tree <Button-3> [list ::Interactions::Tabs::show_context_menu %X %Y]

    # Show placeholder
    show_table_placeholder

    return $tab
}

################################################################################
# Table Population
################################################################################

proc ::Interactions::Tabs::refresh_table {} {
    variable table_tree

    if {$table_tree eq "" || ![winfo exists $table_tree]} {
        return
    }

    # Clear existing
    $table_tree delete [$table_tree children {}]

    # Get interactions
    set interactions [::Interactions::Data::retrieve interactions]

    if {[llength $interactions] == 0} {
        show_table_placeholder
        return
    }

    hide_table_placeholder

    # Apply filters
    set show_hbonds [::Interactions::Config::get showHbonds]
    set show_salt [::Interactions::Config::get showSalt]
    set show_contacts [::Interactions::Config::get showContacts]
    set pers_min [::Interactions::Config::get persistenceMin]
    set pers_max [::Interactions::Config::get persistenceMax]

    set row_id 0
    foreach interaction $interactions {
        set type [dict get $interaction type]

        # Apply type filter
        if {$type eq "hbond" && !$show_hbonds} continue
        if {$type eq "salt" && !$show_salt} continue
        if {$type eq "contact" && !$show_contacts} continue

        set residA [dict get $interaction residA]
        set chainA [dict get $interaction chainA]
        set resnameA [dict get $interaction resnameA]
        set residB [dict get $interaction residB]
        set chainB [dict get $interaction chainB]
        set resnameB [dict get $interaction resnameB]

        set persistence "-"
        if {[dict exists $interaction persistence]} {
            set persistence [dict get $interaction persistence]
            # Apply persistence range filter (only for trajectory analysis)
            if {$persistence < $pers_min || $persistence > $pers_max} continue
        }

        # Format residue display
        set resA_display "${resnameA}${residA}"
        set resB_display "${resnameB}${residB}"

        # For H-bonds in detailed mode, include atom names
        if {$type eq "hbond" && [::Interactions::Config::get hbondDetailedMode]} {
            if {[dict exists $interaction atomA]} {
                set atomA [dict get $interaction atomA]
                set resA_display "${resnameA}${residA}:${atomA}"
            }
            if {[dict exists $interaction atomB]} {
                set atomB [dict get $interaction atomB]
                set resB_display "${resnameB}${residB}:${atomB}"
            }
        }

        # Format type display
        set type_display [string totitle $type]
        if {$type eq "salt"} {
            set type_display "Salt Bridge"
        } elseif {$type eq "hbond"} {
            set type_display "H-bond"
        }

        # Get temporal statistics (if available from trajectory analysis)
        set first_frame "-"
        set last_frame "-"
        set longest_stretch "-"
        set pattern_str ""

        if {[dict exists $interaction first_frame]} {
            set first_frame [dict get $interaction first_frame]
        }
        if {[dict exists $interaction last_frame]} {
            set last_frame [dict get $interaction last_frame]
        }
        if {[dict exists $interaction longest_stretch]} {
            set longest_stretch [dict get $interaction longest_stretch]
        }
        if {[dict exists $interaction presence_vector]} {
            set pattern_str [generate_sparkline_pattern [dict get $interaction presence_vector]]
        }

        # Insert row with tag for coloring
        $table_tree insert {} end -id $row_id \
            -values [list $type_display $resA_display $chainA $resB_display $chainB $persistence $first_frame $last_frame $longest_stretch $pattern_str] \
            -tags $type

        incr row_id
    }

    # Apply row coloring
    $table_tree tag configure hbond -foreground [::Interactions::Theme::get_interaction_color hbond]
    $table_tree tag configure salt -foreground [::Interactions::Theme::get_interaction_color salt]
    $table_tree tag configure contact -foreground [::Interactions::Theme::get_interaction_color contact]

    # Apply current sort
    apply_current_sort
}

proc ::Interactions::Tabs::clear_table {} {
    variable table_tree

    if {$table_tree ne "" && [winfo exists $table_tree]} {
        $table_tree delete [$table_tree children {}]
    }

    show_table_placeholder
}

################################################################################
# Sorting
################################################################################

proc ::Interactions::Tabs::sort_table {column} {
    variable table_tree
    variable current_sort_column
    variable current_sort_direction

    if {$current_sort_column eq $column} {
        # Toggle direction
        if {$current_sort_direction eq "decreasing"} {
            set current_sort_direction "increasing"
        } else {
            set current_sort_direction "decreasing"
        }
    } else {
        set current_sort_column $column
        set current_sort_direction "decreasing"
    }

    apply_current_sort
}

proc ::Interactions::Tabs::apply_current_sort {} {
    variable table_tree
    variable current_sort_column
    variable current_sort_direction

    if {$table_tree eq "" || ![winfo exists $table_tree]} {
        return
    }

    set items [$table_tree children {}]
    if {[llength $items] == 0} {
        return
    }

    # Get column index
    set columns {type resA chainA resB chainB persistence first last longest pattern}
    set col_idx [lsearch -exact $columns $current_sort_column]

    # Build sortable list
    set sort_data {}
    foreach item $items {
        set values [$table_tree item $item -values]
        set sort_val [lindex $values $col_idx]

        # Handle numeric sorting for numeric columns
        if {$current_sort_column in {persistence first last longest}} {
            if {$sort_val eq "-"} {
                set sort_val -1
            }
            set sort_val [expr {double($sort_val)}]
        }

        lappend sort_data [list $item $sort_val]
    }

    # Sort
    if {$current_sort_column in {persistence first last longest}} {
        set sort_data [lsort -real -$current_sort_direction -index 1 $sort_data]
    } else {
        set sort_data [lsort -dictionary -$current_sort_direction -index 1 $sort_data]
    }

    # Reorder items
    set idx 0
    foreach pair $sort_data {
        set item [lindex $pair 0]
        $table_tree move $item {} $idx
        incr idx
    }
}

################################################################################
# Sparkline Pattern Generation
################################################################################

proc ::Interactions::Tabs::generate_sparkline_pattern {presence_vector} {
    # Generate a text-based sparkline representation of presence over time
    # Uses block characters to show presence density
    #
    # For very long trajectories, we compress to a fixed width

    set n [llength $presence_vector]
    if {$n == 0} {
        return ""
    }

    # Target width for the sparkline (characters)
    set target_width 20

    if {$n <= $target_width} {
        # Short trajectory - show each frame
        set pattern ""
        foreach p $presence_vector {
            if {$p} {
                append pattern "\u2588"  ;# Full block
            } else {
                append pattern "\u2591"  ;# Light shade
            }
        }
        return $pattern
    }

    # Longer trajectory - compress by binning
    set bin_size [expr {double($n) / $target_width}]
    set pattern ""

    for {set i 0} {$i < $target_width} {incr i} {
        set start_idx [expr {int($i * $bin_size)}]
        set end_idx [expr {min($n - 1, int(($i + 1) * $bin_size) - 1)}]

        # Calculate density in this bin
        set count 0
        for {set j $start_idx} {$j <= $end_idx} {incr j} {
            if {[lindex $presence_vector $j]} {
                incr count
            }
        }
        set bin_len [expr {$end_idx - $start_idx + 1}]
        set density [expr {double($count) / $bin_len}]

        # Map density to character
        if {$density >= 0.8} {
            append pattern "\u2588"  ;# Full block (80-100% present)
        } elseif {$density >= 0.5} {
            append pattern "\u2593"  ;# Dark shade (50-80%)
        } elseif {$density >= 0.2} {
            append pattern "\u2592"  ;# Medium shade (20-50%)
        } elseif {$density > 0} {
            append pattern "\u2591"  ;# Light shade (1-20%)
        } else {
            append pattern "\u00B7"  ;# Middle dot (0% present)
        }
    }

    return $pattern
}

################################################################################
# Interaction Actions
################################################################################

proc ::Interactions::Tabs::on_table_double_click {} {
    zoom_to_selection
}

proc ::Interactions::Tabs::zoom_to_selection {} {
    variable table_tree

    set selection [$table_tree selection]
    if {[llength $selection] == 0} {
        return
    }

    set item [lindex $selection 0]
    set values [$table_tree item $item -values]

    # Parse residue info
    lassign $values type resA chainA resB chainB persistence

    # Extract resid from "RES123" or "RES123:ATOM" format (permissive for non-standard residue names)
    regexp {^(.+?)(\d+)(?::(.+))?$} $resA -> resnameA residA
    regexp {^(.+?)(\d+)(?::(.+))?$} $resB -> resnameB residB

    # Create selection and zoom
    set molid [::Interactions::Input::get_selected_molid]
    if {$molid < 0} return

    set seltext "(resid $residA and chain $chainA) or (resid $residB and chain $chainB)"

    if {[catch {
        set sel [atomselect $molid $seltext]
        set center [measure center $sel]
        $sel delete

        # Zoom in VMD
        molinfo $molid set center $center
        display resetview
    } err]} {
        puts "Zoom error: $err"
    }
}

proc ::Interactions::Tabs::highlight_in_vmd {} {
    variable table_tree

    set selection [$table_tree selection]
    if {[llength $selection] == 0} {
        return
    }

    # Build selection text for all selected interactions
    set seltext_parts {}

    foreach item $selection {
        set values [$table_tree item $item -values]
        lassign $values type resA chainA resB chainB persistence

        regexp {^(.+?)(\d+)(?::(.+))?$} $resA -> resnameA residA
        regexp {^(.+?)(\d+)(?::(.+))?$} $resB -> resnameB residB

        lappend seltext_parts "(resid $residA and chain $chainA)"
        lappend seltext_parts "(resid $residB and chain $chainB)"
    }

    set seltext [join $seltext_parts " or "]
    puts "Selecting in VMD: $seltext"

    # Create VMD selection (user can view with Graphics > Representations)
    set molid [::Interactions::Input::get_selected_molid]
    if {$molid >= 0} {
        atomselect macro interaction_highlight $seltext
        puts "Created atomselect macro 'interaction_highlight'"
    }
}

proc ::Interactions::Tabs::copy_selection {} {
    variable table_tree

    set selection [$table_tree selection]
    if {[llength $selection] == 0} {
        return
    }

    set text "Type\tResidueA\tChainA\tResidueB\tChainB\tPersistence\tFirst\tLast\tLongest\tPattern\n"

    foreach item $selection {
        set values [$table_tree item $item -values]
        set text "$text[join $values \t]\n"
    }

    clipboard clear
    clipboard append $text
}

proc ::Interactions::Tabs::show_context_menu {x y} {
    variable table_tree

    # Convert screen coordinates to widget-relative coordinates for identify
    set wx [expr {$x - [winfo rootx $table_tree]}]
    set wy [expr {$y - [winfo rooty $table_tree]}]
    set item [$table_tree identify item $wx $wy]
    if {$item ne ""} {
        $table_tree selection set $item
    }

    tk_popup $table_tree.context $x $y
}

################################################################################
# Pair Timeline Integration
################################################################################

proc ::Interactions::Tabs::view_pair_timeline_from_table {} {
    variable table_tree

    set selection [$table_tree selection]
    if {[llength $selection] == 0} {
        return
    }

    set item [lindex $selection 0]
    set values [$table_tree item $item -values]

    # Parse residue info to reconstruct the interaction key
    lassign $values type resA chainA resB chainB persistence

    # Initialize atom variables before regex (group 3 may not capture)
    set atomA ""
    set atomB ""

    # Extract resid from "RES123" or "RES123:ATOM" format
    if {[regexp {^(.+?)(\d+)(?::(.+))?$} $resA -> resnameA residA atomA]} {
        # good
    }
    if {[regexp {^(.+?)(\d+)(?::(.+))?$} $resB -> resnameB residB atomB]} {
        # good
    }

    # Construct the interaction key
    # For h-bonds in detailed mode with atoms
    if {$atomA ne "" && $atomB ne ""} {
        # Detailed H-bond key format: chainA:residA:atomA|chainB:residB:atomB (canonical order)
        set keyA "${chainA}:${residA}:${atomA}"
        set keyB "${chainB}:${residB}:${atomB}"
        if {$keyA < $keyB} {
            set key "${keyA}|${keyB}"
        } else {
            set key "${keyB}|${keyA}"
        }
    } else {
        # Standard residue pair key format: chainA:residA-chainB:residB (canonical order)
        if {$chainA > $chainB || ($chainA eq $chainB && $residA > $residB)} {
            set key "${chainB}:${residB}-${chainA}:${residA}"
        } else {
            set key "${chainA}:${residA}-${chainB}:${residB}"
        }
    }

    # Switch to Pair Timeline tab
    set notebook [::Interactions::GUI::get_notebook]
    if {$notebook ne "" && [winfo exists $notebook]} {
        # Find the pair timeline tab
        foreach tab [$notebook tabs] {
            if {[string match "*pair_timeline*" $tab]} {
                $notebook select $tab
                break
            }
        }
    }

    # Select the pair in the pair timeline tab
    after 100 [list ::Interactions::Tabs::select_pair_in_timeline $key]
}

################################################################################
# Placeholder
################################################################################

proc ::Interactions::Tabs::show_table_placeholder {} {
    variable table_tree
    variable table_frame

    if {![winfo exists $table_frame.placeholder]} {
        label $table_frame.placeholder -text "No interaction data.\nRun analysis to see results." \
            -font BodyFont -foreground gray -justify center
    }
    place $table_frame.placeholder -relx 0.5 -rely 0.5 -anchor center
}

proc ::Interactions::Tabs::hide_table_placeholder {} {
    variable table_frame

    if {[winfo exists $table_frame.placeholder]} {
        place forget $table_frame.placeholder
    }
}

puts "Interactions::Tabs::Table module loaded"
