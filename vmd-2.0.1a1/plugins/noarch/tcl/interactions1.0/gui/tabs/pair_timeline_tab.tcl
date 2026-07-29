################################################################################
# Pair Timeline Tab Module
# Displays per-pair interaction timelines as a raster plot
# Rows = individual pairs, Columns = frames, Color = present/absent
################################################################################

namespace eval ::Interactions::Tabs {
    variable pair_timeline_canvas ""
    variable pair_timeline_frame ""
    variable pair_timeline_label_canvas ""

    # Display state
    variable pt_selected_key ""
    variable pt_hover_key ""
    variable pt_sort_mode "persistence"  ;# persistence, first_frame, alphabetical, type
    variable pt_page 0
    variable pt_page_size 100
    variable pt_total_pairs 0

    # Layout constants
    variable pt_row_height 16
    variable pt_label_width 120
    variable pt_cell_width 2

    # Detail panel
    variable pt_detail_frame ""

    # Cached display data
    variable pt_display_data {}
    variable pt_row_map
    array set pt_row_map {}  ;# Maps y coordinate ranges to pair keys

    # VMD frame tracking
    variable pt_vmd_frame_cursor -1
    variable pt_frame_trace_id ""
}

################################################################################
# Tab Creation
################################################################################

proc ::Interactions::Tabs::create_pair_timeline_tab {notebook} {
    variable pair_timeline_canvas
    variable pair_timeline_frame
    variable pair_timeline_label_canvas
    variable pt_detail_frame

    set tab [ttk::frame $notebook.pair_timeline -padding 0]
    $notebook add $tab -text "Pair Timeline"

    grid rowconfigure $tab 0 -weight 0
    grid rowconfigure $tab 1 -weight 1
    grid rowconfigure $tab 2 -weight 0
    grid columnconfigure $tab 0 -weight 1

    # Controls frame
    set controls [ttk::frame $tab.controls]
    grid $controls -row 0 -column 0 -sticky ew -padx 5 -pady {5 2}

    # Sort selector
    ttk::label $controls.sort_lbl -text "Sort by:" -font BodyFont
    pack $controls.sort_lbl -side left -padx {0 4}

    ttk::combobox $controls.sort -textvariable ::Interactions::Tabs::pt_sort_mode \
        -values {persistence first_frame alphabetical type longest_stretch} \
        -state readonly -width 14 -font BodyFont
    pack $controls.sort -side left -padx {0 12}
    bind $controls.sort <<ComboboxSelected>> {::Interactions::Tabs::refresh_pair_timeline}

    # Type filters
    ttk::separator $controls.sep1 -orient vertical
    pack $controls.sep1 -side left -fill y -padx 12 -pady 2

    ttk::label $controls.show_lbl -text "Show:" -font BodyFont
    pack $controls.show_lbl -side left -padx {0 4}

    ttk::checkbutton $controls.hb -text "H-bonds" \
        -variable ::Interactions::Config::settings(showHbonds) \
        -command {::Interactions::Tabs::refresh_pair_timeline}
    pack $controls.hb -side left -padx 4

    ttk::checkbutton $controls.salt -text "Salt" \
        -variable ::Interactions::Config::settings(showSalt) \
        -command {::Interactions::Tabs::refresh_pair_timeline}
    pack $controls.salt -side left -padx 4

    ttk::checkbutton $controls.cont -text "Contacts" \
        -variable ::Interactions::Config::settings(showContacts) \
        -command {::Interactions::Tabs::refresh_pair_timeline}
    pack $controls.cont -side left -padx 4

    # Persistence filter
    ttk::separator $controls.sep2 -orient vertical
    pack $controls.sep2 -side left -fill y -padx 12 -pady 2

    ttk::label $controls.pers_lbl -text "Persistence:" -font BodyFont
    pack $controls.pers_lbl -side left -padx {0 4}

    spinbox $controls.pers_min -from 0.0 -to 100.0 -increment 5.0 -width 5 \
        -textvariable ::Interactions::Config::settings(persistenceMin) \
        -font BodyFont -command {::Interactions::Tabs::refresh_pair_timeline}
    pack $controls.pers_min -side left
    bind $controls.pers_min <Return> {::Interactions::Tabs::refresh_pair_timeline}

    ttk::label $controls.pers_dash -text "-" -font BodyFont
    pack $controls.pers_dash -side left -padx 2

    spinbox $controls.pers_max -from 0.0 -to 100.0 -increment 5.0 -width 5 \
        -textvariable ::Interactions::Config::settings(persistenceMax) \
        -font BodyFont -command {::Interactions::Tabs::refresh_pair_timeline}
    pack $controls.pers_max -side left
    bind $controls.pers_max <Return> {::Interactions::Tabs::refresh_pair_timeline}

    ttk::label $controls.pers_pct -text "%" -font BodyFont
    pack $controls.pers_pct -side left -padx {2 0}

    # Pagination controls
    ttk::separator $controls.sep3 -orient vertical
    pack $controls.sep3 -side left -fill y -padx 12 -pady 2

    ttk::button $controls.prev -text "\u25C0 Prev" -width 8 \
        -command {::Interactions::Tabs::pt_prev_page}
    pack $controls.prev -side left -padx 2

    ttk::label $controls.page_info -text "Page 1/1" -font BodyFont -width 12
    pack $controls.page_info -side left -padx 4

    ttk::button $controls.next -text "Next \u25B6" -width 8 \
        -command {::Interactions::Tabs::pt_next_page}
    pack $controls.next -side left -padx 2

    # Export button (right side)
    ttk::button $controls.export -text "Export CSV" -width 10 \
        -command {::Interactions::Tabs::export_pair_timeline_csv}
    pack $controls.export -side right -padx 5

    # Main content area (split: left labels, right raster)
    set main_frame [ttk::frame $tab.main]
    grid $main_frame -row 1 -column 0 -sticky nsew -padx 5 -pady 2

    grid rowconfigure $main_frame 0 -weight 0  ;# Header
    grid rowconfigure $main_frame 1 -weight 1  ;# Content
    grid columnconfigure $main_frame 0 -weight 0  ;# Labels
    grid columnconfigure $main_frame 1 -weight 1  ;# Raster

    # Frame axis header
    set header_frame [ttk::frame $main_frame.header]
    grid $header_frame -row 0 -column 0 -columnspan 2 -sticky ew

    # Spacer for label column
    ttk::label $header_frame.spacer -text "" -width 18
    pack $header_frame.spacer -side left

    # Frame axis canvas
    set axis_canvas [canvas $header_frame.axis -height 25 -bg white -highlightthickness 0]
    pack $axis_canvas -side left -fill x -expand 1

    # Label column (fixed width)
    set label_frame [ttk::frame $main_frame.labels]
    grid $label_frame -row 1 -column 0 -sticky ns

    set pair_timeline_label_canvas [canvas $label_frame.canvas -width 140 -bg white \
        -highlightthickness 0]
    pack $pair_timeline_label_canvas -fill both -expand 1

    # Raster canvas frame
    set pair_timeline_frame [ttk::frame $main_frame.raster]
    grid $pair_timeline_frame -row 1 -column 1 -sticky nsew

    grid rowconfigure $pair_timeline_frame 0 -weight 1
    grid columnconfigure $pair_timeline_frame 0 -weight 1

    set pair_timeline_canvas [canvas $pair_timeline_frame.canvas -bg white \
        -highlightthickness 0]

    set vsb [ttk::scrollbar $pair_timeline_frame.vsb -orient vertical \
        -command [list ::Interactions::Tabs::pt_scroll_y]]
    set hsb [ttk::scrollbar $pair_timeline_frame.hsb -orient horizontal \
        -command "$pair_timeline_canvas xview"]

    $pair_timeline_canvas configure -yscrollcommand [list ::Interactions::Tabs::pt_sync_scroll_y] \
        -xscrollcommand "$hsb set"

    grid $pair_timeline_canvas -row 0 -column 0 -sticky nsew
    grid $vsb -row 0 -column 1 -sticky ns
    grid $hsb -row 1 -column 0 -sticky ew

    # Detail panel at bottom
    set pt_detail_frame [ttk::labelframe $tab.detail -text "Selected Pair Details" -padding {8 4}]
    grid $pt_detail_frame -row 2 -column 0 -sticky ew -padx 5 -pady {2 5}

    ttk::label $pt_detail_frame.info -text "Click on a pair to see details" \
        -font BodyFont -foreground gray
    pack $pt_detail_frame.info -side left

    # Bindings
    bind $pair_timeline_canvas <Configure> [list ::Interactions::Tabs::on_pair_timeline_resize %w %h]
    bind $pair_timeline_canvas <Motion> [list ::Interactions::Tabs::on_pt_motion %x %y]
    bind $pair_timeline_canvas <Leave> [list ::Interactions::Tabs::hide_pt_tooltip]
    bind $pair_timeline_canvas <Button-1> [list ::Interactions::Tabs::on_pt_click %x %y]
    bind $pair_timeline_canvas <MouseWheel> [list ::Interactions::Tabs::on_pt_mousewheel %D]

    bind $pair_timeline_label_canvas <Button-1> [list ::Interactions::Tabs::on_pt_label_click %x %y]
    bind $pair_timeline_label_canvas <Motion> [list ::Interactions::Tabs::on_pt_label_motion %x %y]
    bind $pair_timeline_label_canvas <Leave> [list ::Interactions::Tabs::hide_pt_tooltip]

    # Setup VMD frame tracking
    setup_pt_vmd_frame_trace

    # Show placeholder
    show_pair_timeline_placeholder

    return $tab
}

################################################################################
# Synchronized Scrolling
################################################################################

proc ::Interactions::Tabs::pt_scroll_y {args} {
    variable pair_timeline_canvas
    variable pair_timeline_label_canvas

    $pair_timeline_canvas yview {*}$args
    $pair_timeline_label_canvas yview {*}$args
}

proc ::Interactions::Tabs::pt_sync_scroll_y {first last} {
    variable pair_timeline_canvas
    variable pair_timeline_label_canvas

    # Update scrollbar
    set parent [winfo parent $pair_timeline_canvas]
    if {[winfo exists $parent.vsb]} {
        $parent.vsb set $first $last
    }

    # Sync label canvas
    $pair_timeline_label_canvas yview moveto $first
}

################################################################################
# Pagination
################################################################################

proc ::Interactions::Tabs::pt_prev_page {} {
    variable pt_page
    if {$pt_page > 0} {
        incr pt_page -1
        draw_pair_timeline
    }
}

proc ::Interactions::Tabs::pt_next_page {} {
    variable pt_page
    variable pt_page_size
    variable pt_total_pairs

    set max_page [expr {($pt_total_pairs - 1) / $pt_page_size}]
    if {$pt_page < $max_page} {
        incr pt_page 1
        draw_pair_timeline
    }
}

proc ::Interactions::Tabs::pt_update_page_info {} {
    variable pt_page
    variable pt_page_size
    variable pt_total_pairs

    set total_pages [expr {max(1, ($pt_total_pairs + $pt_page_size - 1) / $pt_page_size)}]
    set current_page [expr {$pt_page + 1}]

    set w .interactions
    if {[winfo exists $w.main.paned.right.notebook.pair_timeline.controls.page_info]} {
        $w.main.paned.right.notebook.pair_timeline.controls.page_info configure \
            -text "Page $current_page/$total_pages ($pt_total_pairs pairs)"
    }
}

################################################################################
# Main Drawing
################################################################################

proc ::Interactions::Tabs::draw_pair_timeline {} {
    variable pair_timeline_canvas
    variable pair_timeline_label_canvas
    variable pt_display_data
    variable pt_row_map
    variable pt_sort_mode
    variable pt_page
    variable pt_page_size
    variable pt_total_pairs
    variable pt_row_height
    variable pt_label_width
    variable pt_cell_width

    if {$pair_timeline_canvas eq "" || ![winfo exists $pair_timeline_canvas]} {
        return
    }

    # Get filtered interactions
    set interactions [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set num_frames [::Interactions::Data::get_num_frames]

    if {[llength $interactions] == 0 || $num_frames == 0} {
        show_pair_timeline_placeholder
        return
    }

    hide_pair_timeline_placeholder

    # Sort interactions
    set sorted_interactions [sort_interactions_for_timeline $interactions $pt_sort_mode]
    set pt_total_pairs [llength $sorted_interactions]

    # Apply pagination
    set start_idx [expr {$pt_page * $pt_page_size}]
    set end_idx [expr {min($start_idx + $pt_page_size - 1, $pt_total_pairs - 1)}]

    if {$start_idx >= $pt_total_pairs} {
        set pt_page 0
        set start_idx 0
        set end_idx [expr {min($pt_page_size - 1, $pt_total_pairs - 1)}]
    }

    set display_interactions [lrange $sorted_interactions $start_idx $end_idx]
    set pt_display_data $display_interactions

    pt_update_page_info

    # Clear canvases
    $pair_timeline_canvas delete all
    $pair_timeline_label_canvas delete all

    set width [winfo width $pair_timeline_canvas]
    set height [winfo height $pair_timeline_canvas]

    if {$width < 50 || $height < 50} return

    # Calculate cell width based on available space and number of frames
    set available_width [expr {$width - 20}]
    set pt_cell_width [expr {max(1, int($available_width / double($num_frames)))}]

    # Build row map for click detection
    # Reset the row map (handle case where it might not be an array)
    catch {array unset pt_row_map}
    catch {unset pt_row_map}
    array set pt_row_map {}

    set n_display [llength $display_interactions]
    set total_height [expr {$n_display * $pt_row_height}]

    # Draw each pair's timeline
    set y 0
    foreach interaction $display_interactions {
        set key [dict get $interaction key]
        set type [dict get $interaction type]
        set persistence [dict get $interaction persistence]

        # Get presence vector
        if {[dict exists $interaction presence_vector]} {
            set presence [dict get $interaction presence_vector]
        } else {
            # Fallback: no presence data
            set presence [lrepeat $num_frames 0]
        }

        # Store row mapping
        set pt_row_map($y,[expr {$y + $pt_row_height}]) $key

        # Draw label
        set label [format_pair_label $interaction]
        set label_color [::Interactions::Theme::get_interaction_color $type]

        $pair_timeline_label_canvas create rectangle 0 $y $pt_label_width [expr {$y + $pt_row_height}] \
            -fill white -outline "#e0e0e0" -tags [list label_bg "label_$key"]

        $pair_timeline_label_canvas create text 5 [expr {$y + $pt_row_height/2}] \
            -text $label -anchor w -font SmallFont -fill "#333333" \
            -tags [list label_text "label_$key"]

        # Draw presence cells
        set x 0
        set frame_idx 0
        foreach present $presence {
            if {$present} {
                set color [::Interactions::Theme::get_interaction_color $type]
            } else {
                set color "#f5f5f5"
            }

            $pair_timeline_canvas create rectangle $x $y \
                [expr {$x + $pt_cell_width}] [expr {$y + $pt_row_height}] \
                -fill $color -outline "" \
                -tags [list cell "cell_${key}_${frame_idx}" "row_$key"]

            set x [expr {$x + $pt_cell_width}]
            incr frame_idx
        }

        # Draw row separator
        $pair_timeline_canvas create line 0 [expr {$y + $pt_row_height}] \
            [expr {$num_frames * $pt_cell_width}] [expr {$y + $pt_row_height}] \
            -fill "#e8e8e8" -tags grid

        set y [expr {$y + $pt_row_height}]
    }

    # Configure scroll regions
    set raster_width [expr {$num_frames * $pt_cell_width}]
    $pair_timeline_canvas configure -scrollregion [list 0 0 $raster_width $total_height]
    $pair_timeline_label_canvas configure -scrollregion [list 0 0 $pt_label_width $total_height]

    # Draw frame axis
    draw_pt_frame_axis $num_frames

    # Update VMD frame cursor position
    after 50 [namespace code update_pt_vmd_cursor]
}

proc ::Interactions::Tabs::draw_pt_frame_axis {num_frames} {
    variable pt_cell_width

    set w .interactions
    set axis_canvas $w.main.paned.right.notebook.pair_timeline.main.header.axis

    if {![winfo exists $axis_canvas]} return

    $axis_canvas delete all

    set width [winfo width $axis_canvas]

    # Determine tick interval based on num_frames
    if {$num_frames <= 100} {
        set tick_interval 10
    } elseif {$num_frames <= 500} {
        set tick_interval 50
    } elseif {$num_frames <= 2000} {
        set tick_interval 100
    } else {
        set tick_interval 500
    }

    # Draw axis
    $axis_canvas create line 0 24 $width 24 -fill "#666666"

    for {set f 0} {$f < $num_frames} {incr f $tick_interval} {
        set x [expr {$f * $pt_cell_width}]
        $axis_canvas create line $x 20 $x 24 -fill "#666666"
        $axis_canvas create text $x 10 -text $f -font SmallFont -fill "#666666" -anchor s
    }
}

proc ::Interactions::Tabs::refresh_pair_timeline {} {
    variable pt_page
    set pt_page 0
    draw_pair_timeline
}

################################################################################
# Sorting
################################################################################

proc ::Interactions::Tabs::sort_interactions_for_timeline {interactions mode} {
    switch $mode {
        "persistence" {
            return [lsort -command ::Interactions::Tabs::cmp_by_persistence_desc $interactions]
        }
        "first_frame" {
            return [lsort -command ::Interactions::Tabs::cmp_by_first_frame $interactions]
        }
        "alphabetical" {
            return [lsort -command ::Interactions::Tabs::cmp_by_label $interactions]
        }
        "type" {
            return [lsort -command ::Interactions::Tabs::cmp_by_type $interactions]
        }
        "longest_stretch" {
            return [lsort -command ::Interactions::Tabs::cmp_by_longest_stretch $interactions]
        }
        default {
            return $interactions
        }
    }
}

proc ::Interactions::Tabs::cmp_by_persistence_desc {a b} {
    set pa [dict get $a persistence]
    set pb [dict get $b persistence]
    if {$pa > $pb} { return -1 }
    if {$pa < $pb} { return 1 }
    return 0
}

proc ::Interactions::Tabs::cmp_by_first_frame {a b} {
    set fa -1
    set fb -1
    if {[dict exists $a first_frame]} { set fa [dict get $a first_frame] }
    if {[dict exists $b first_frame]} { set fb [dict get $b first_frame] }
    return [expr {$fa - $fb}]
}

proc ::Interactions::Tabs::cmp_by_label {a b} {
    set la [format_pair_label $a]
    set lb [format_pair_label $b]
    return [string compare $la $lb]
}

proc ::Interactions::Tabs::cmp_by_type {a b} {
    set type_order {hbond salt contact}
    set ta [dict get $a type]
    set tb [dict get $b type]
    set ia [lsearch $type_order $ta]
    set ib [lsearch $type_order $tb]
    if {$ia != $ib} {
        return [expr {$ia - $ib}]
    }
    # Within same type, sort by persistence
    return [cmp_by_persistence_desc $a $b]
}

proc ::Interactions::Tabs::cmp_by_longest_stretch {a b} {
    set sa 0
    set sb 0
    if {[dict exists $a longest_stretch]} { set sa [dict get $a longest_stretch] }
    if {[dict exists $b longest_stretch]} { set sb [dict get $b longest_stretch] }
    # Descending order
    return [expr {$sb - $sa}]
}

################################################################################
# Helper Functions
################################################################################

proc ::Interactions::Tabs::format_pair_label {interaction} {
    set resnameA [dict get $interaction resnameA]
    set residA [dict get $interaction residA]
    set chainA [dict get $interaction chainA]
    set resnameB [dict get $interaction resnameB]
    set residB [dict get $interaction residB]
    set chainB [dict get $interaction chainB]

    return "${resnameA}${residA}:${chainA}-${resnameB}${residB}:${chainB}"
}

proc ::Interactions::Tabs::get_pair_at_y {y} {
    variable pt_row_map
    variable pt_row_height

    foreach key [array names pt_row_map] {
        lassign [split $key ","] y1 y2
        if {$y >= $y1 && $y < $y2} {
            return $pt_row_map($key)
        }
    }
    return ""
}

################################################################################
# Event Handlers
################################################################################

proc ::Interactions::Tabs::on_pair_timeline_resize {width height} {
    after cancel [namespace code draw_pair_timeline]
    after 150 [namespace code draw_pair_timeline]
}

proc ::Interactions::Tabs::on_pt_motion {x y} {
    variable pair_timeline_canvas
    variable pt_cell_width
    variable pt_row_height
    variable pt_display_data

    # Convert canvas coordinates
    set cx [$pair_timeline_canvas canvasx $x]
    set cy [$pair_timeline_canvas canvasy $y]

    # Find which row
    set row_idx [expr {int($cy / $pt_row_height)}]
    if {$row_idx < 0 || $row_idx >= [llength $pt_display_data]} {
        hide_pt_tooltip
        return
    }

    # Find which frame
    set frame_idx [expr {int($cx / $pt_cell_width)}]
    set num_frames [::Interactions::Data::get_num_frames]
    if {$frame_idx < 0 || $frame_idx >= $num_frames} {
        hide_pt_tooltip
        return
    }

    # Get interaction info
    set interaction [lindex $pt_display_data $row_idx]
    set label [format_pair_label $interaction]
    set type [dict get $interaction type]
    set persistence [dict get $interaction persistence]

    # Check if present in this frame
    set present "No"
    if {[dict exists $interaction presence_vector]} {
        set pv [dict get $interaction presence_vector]
        if {[lindex $pv $frame_idx]} {
            set present "Yes"
        }
    }

    set tooltip "$label\nType: $type\nFrame: $frame_idx\nPresent: $present\nPersistence: ${persistence}%"
    show_pt_tooltip $x $y $tooltip
}

proc ::Interactions::Tabs::on_pt_label_motion {x y} {
    variable pair_timeline_label_canvas
    variable pt_row_height
    variable pt_display_data

    set cy [$pair_timeline_label_canvas canvasy $y]
    set row_idx [expr {int($cy / $pt_row_height)}]

    if {$row_idx < 0 || $row_idx >= [llength $pt_display_data]} {
        hide_pt_tooltip
        return
    }

    set interaction [lindex $pt_display_data $row_idx]
    set label [format_pair_label $interaction]
    set type [dict get $interaction type]
    set persistence [dict get $interaction persistence]

    set first_frame ""
    set last_frame ""
    set longest ""
    set segments ""

    if {[dict exists $interaction first_frame]} {
        set first_frame [dict get $interaction first_frame]
    }
    if {[dict exists $interaction last_frame]} {
        set last_frame [dict get $interaction last_frame]
    }
    if {[dict exists $interaction longest_stretch]} {
        set longest [dict get $interaction longest_stretch]
    }
    if {[dict exists $interaction num_segments]} {
        set segments [dict get $interaction num_segments]
    }

    set tooltip "$label\nType: $type\nPersistence: ${persistence}%"
    if {$first_frame ne ""} {
        append tooltip "\nFirst frame: $first_frame"
    }
    if {$last_frame ne ""} {
        append tooltip "\nLast frame: $last_frame"
    }
    if {$longest ne ""} {
        append tooltip "\nLongest stretch: $longest frames"
    }
    if {$segments ne ""} {
        append tooltip "\nSegments: $segments"
    }

    show_pt_tooltip $x $y $tooltip
}

proc ::Interactions::Tabs::on_pt_click {x y} {
    variable pair_timeline_canvas
    variable pt_row_height
    variable pt_display_data
    variable pt_selected_key

    set cy [$pair_timeline_canvas canvasy $y]
    set row_idx [expr {int($cy / $pt_row_height)}]

    if {$row_idx < 0 || $row_idx >= [llength $pt_display_data]} {
        return
    }

    set interaction [lindex $pt_display_data $row_idx]
    set key [dict get $interaction key]

    # Update selection
    set pt_selected_key $key

    # Highlight selected row
    highlight_pt_row $key

    # Update detail panel
    update_pt_detail_panel $interaction
}

proc ::Interactions::Tabs::on_pt_label_click {x y} {
    variable pair_timeline_label_canvas
    variable pt_row_height
    variable pt_display_data

    set cy [$pair_timeline_label_canvas canvasy $y]
    set row_idx [expr {int($cy / $pt_row_height)}]

    if {$row_idx < 0 || $row_idx >= [llength $pt_display_data]} {
        return
    }

    set interaction [lindex $pt_display_data $row_idx]
    set key [dict get $interaction key]

    variable pt_selected_key
    set pt_selected_key $key

    highlight_pt_row $key
    update_pt_detail_panel $interaction
}

proc ::Interactions::Tabs::highlight_pt_row {key} {
    variable pair_timeline_canvas
    variable pair_timeline_label_canvas

    # Reset all rows
    $pair_timeline_canvas itemconfigure cell -outline ""
    $pair_timeline_label_canvas itemconfigure label_bg -fill white

    # Highlight selected row
    $pair_timeline_canvas itemconfigure "row_$key" -outline "#2860a0"
    $pair_timeline_label_canvas itemconfigure "label_$key" -fill "#e3f2fd"
}

proc ::Interactions::Tabs::update_pt_detail_panel {interaction} {
    variable pt_detail_frame

    if {![winfo exists $pt_detail_frame]} return

    # Clear existing content
    foreach child [winfo children $pt_detail_frame] {
        destroy $child
    }

    set label [format_pair_label $interaction]
    set type [dict get $interaction type]
    set persistence [dict get $interaction persistence]
    set frames_present [dict get $interaction frames_present]

    # Build detail string
    set detail_text "$label  |  Type: [string totitle $type]  |  "
    append detail_text "Persistence: ${persistence}% ($frames_present frames)"

    if {[dict exists $interaction first_frame]} {
        append detail_text "  |  First: [dict get $interaction first_frame]"
    }
    if {[dict exists $interaction last_frame]} {
        append detail_text "  |  Last: [dict get $interaction last_frame]"
    }
    if {[dict exists $interaction longest_stretch]} {
        append detail_text "  |  Longest: [dict get $interaction longest_stretch] frames"
    }
    if {[dict exists $interaction num_segments]} {
        append detail_text "  |  Segments: [dict get $interaction num_segments]"
    }

    ttk::label $pt_detail_frame.info -text $detail_text -font BodyFont
    pack $pt_detail_frame.info -side left -padx 5

    # Add button to highlight in VMD
    ttk::button $pt_detail_frame.highlight -text "Highlight in VMD" \
        -command [list ::Interactions::Tabs::highlight_pair_in_vmd $interaction]
    pack $pt_detail_frame.highlight -side right -padx 5
}

proc ::Interactions::Tabs::highlight_pair_in_vmd {interaction} {
    # Highlight the selected pair in VMD's OpenGL window
    set residA [dict get $interaction residA]
    set chainA [dict get $interaction chainA]
    set residB [dict get $interaction residB]
    set chainB [dict get $interaction chainB]

    set sel_text "(chain $chainA and resid $residA) or (chain $chainB and resid $residB)"

    if {[catch {
        set molid [::Interactions::Input::get_selected_molid]
        if {$molid >= 0} {
            mol selection $sel_text
            mol representation "Licorice"
            mol addrep $molid
            puts "Highlighted: $sel_text"
        }
    } err]} {
        puts "Could not highlight in VMD: $err"
    }
}

proc ::Interactions::Tabs::on_pt_mousewheel {delta} {
    variable pair_timeline_canvas
    variable pair_timeline_label_canvas

    if {$delta > 0} {
        $pair_timeline_canvas yview scroll -3 units
        $pair_timeline_label_canvas yview scroll -3 units
    } else {
        $pair_timeline_canvas yview scroll 3 units
        $pair_timeline_label_canvas yview scroll 3 units
    }
}

################################################################################
# Tooltip
################################################################################

proc ::Interactions::Tabs::show_pt_tooltip {x y text} {
    variable pair_timeline_canvas

    set canvas_x [expr {[winfo rootx $pair_timeline_canvas] + $x + 15}]
    set canvas_y [expr {[winfo rooty $pair_timeline_canvas] + $y + 15}]

    set tip .pt_tooltip
    if {![winfo exists $tip]} {
        toplevel $tip -bd 1 -bg black
        wm overrideredirect $tip 1
        label $tip.label -bg "#ffffcc" -fg black -font SmallFont -justify left -padx 5 -pady 3
        pack $tip.label
    }

    $tip.label configure -text $text
    wm geometry $tip +${canvas_x}+${canvas_y}
    wm deiconify $tip
    raise $tip
}

proc ::Interactions::Tabs::hide_pt_tooltip {} {
    set tip .pt_tooltip
    if {[winfo exists $tip]} {
        wm withdraw $tip
    }
}

################################################################################
# Placeholder
################################################################################

proc ::Interactions::Tabs::show_pair_timeline_placeholder {} {
    variable pair_timeline_canvas
    variable pair_timeline_label_canvas

    if {$pair_timeline_canvas eq "" || ![winfo exists $pair_timeline_canvas]} {
        return
    }

    $pair_timeline_canvas delete all
    $pair_timeline_label_canvas delete all

    set width [winfo width $pair_timeline_canvas]
    set height [winfo height $pair_timeline_canvas]

    $pair_timeline_canvas create text [expr {$width / 2}] [expr {$height / 2}] \
        -text "No interaction data.\nRun trajectory analysis to see pair timelines." \
        -font BodyFont -fill gray -justify center -tags placeholder
}

proc ::Interactions::Tabs::hide_pair_timeline_placeholder {} {
    variable pair_timeline_canvas

    if {$pair_timeline_canvas ne "" && [winfo exists $pair_timeline_canvas]} {
        $pair_timeline_canvas delete placeholder
    }
}

################################################################################
# Public API for external access
################################################################################

proc ::Interactions::Tabs::select_pair_in_timeline {key} {
    # Called from table tab to jump to a specific pair
    variable pt_display_data
    variable pt_page
    variable pt_page_size
    variable pt_selected_key

    # Find the pair in the full sorted list
    set interactions [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set sorted [sort_interactions_for_timeline $interactions $::Interactions::Tabs::pt_sort_mode]

    set idx 0
    foreach int $sorted {
        if {[dict get $int key] eq $key} {
            # Calculate which page this pair is on
            set pt_page [expr {$idx / $pt_page_size}]
            set pt_selected_key $key

            # Redraw and highlight
            draw_pair_timeline
            highlight_pt_row $key

            # Update detail panel
            update_pt_detail_panel $int

            return 1
        }
        incr idx
    }

    return 0
}

################################################################################
# VMD Frame Synchronization
################################################################################

proc ::Interactions::Tabs::setup_pt_vmd_frame_trace {} {
    variable pt_frame_trace_id

    # Setup trace on VMD frame variable if VMD is available
    if {[info commands vmd_frame] ne ""} {
        # Use VMD's frame callback mechanism
        if {[catch {
            global vmd_frame
            trace add variable vmd_frame write [namespace code on_vmd_frame_changed]
            set pt_frame_trace_id "vmd_frame"
        } err]} {
            puts "Pair Timeline: Could not setup VMD frame trace: $err"
        }
    }
}

proc ::Interactions::Tabs::on_vmd_frame_changed {args} {
    variable pair_timeline_canvas

    # Only update if the canvas exists and is visible
    if {$pair_timeline_canvas eq "" || ![winfo exists $pair_timeline_canvas]} {
        return
    }

    # Check if pair timeline tab is currently visible
    set notebook [::Interactions::GUI::get_notebook]
    if {$notebook eq "" || ![winfo exists $notebook]} {
        return
    }

    set current_tab [$notebook select]
    if {![string match "*pair_timeline*" $current_tab]} {
        return
    }

    # Get current VMD frame
    if {[catch {
        set molid [::Interactions::Input::get_selected_molid]
        if {$molid >= 0} {
            set vmd_frame [molinfo $molid get frame]
            draw_pt_vmd_frame_cursor $vmd_frame
        }
    } err]} {
        # Silently ignore errors
    }
}

proc ::Interactions::Tabs::draw_pt_vmd_frame_cursor {vmd_frame} {
    variable pair_timeline_canvas
    variable pt_cell_width
    variable pt_display_data
    variable pt_row_height
    variable pt_vmd_frame_cursor

    if {$pair_timeline_canvas eq "" || ![winfo exists $pair_timeline_canvas]} {
        return
    }

    # Get analysis frame range to calculate relative position
    set frame_start [::Interactions::Data::retrieve frame_start]
    set num_frames [::Interactions::Data::get_num_frames]

    if {$num_frames == 0} {
        return
    }

    # Calculate relative frame index within analysis range
    set rel_frame [expr {$vmd_frame - $frame_start}]

    # Check if frame is within analysis range
    if {$rel_frame < 0 || $rel_frame >= $num_frames} {
        # Frame is outside analysis range, hide cursor
        $pair_timeline_canvas delete vmd_cursor
        return
    }

    set pt_vmd_frame_cursor $rel_frame

    # Calculate x position
    set x [expr {$rel_frame * $pt_cell_width + $pt_cell_width / 2}]

    # Remove old cursor
    $pair_timeline_canvas delete vmd_cursor

    # Draw new cursor line
    set n_rows [llength $pt_display_data]
    set total_height [expr {$n_rows * $pt_row_height}]

    if {$total_height > 0} {
        # Draw a bright vertical line
        $pair_timeline_canvas create line $x 0 $x $total_height \
            -fill "#ff4444" -width 2 -tags vmd_cursor

        # Draw frame number indicator at top
        $pair_timeline_canvas create rectangle [expr {$x - 20}] 0 [expr {$x + 20}] 14 \
            -fill "#ff4444" -outline "" -tags vmd_cursor
        $pair_timeline_canvas create text $x 7 \
            -text "F:$vmd_frame" -anchor center -font SmallFont -fill white -tags vmd_cursor
    }
}

proc ::Interactions::Tabs::update_pt_vmd_cursor {} {
    # Manual update of VMD cursor - can be called after redraw
    if {[catch {
        set molid [::Interactions::Input::get_selected_molid]
        if {$molid >= 0} {
            set vmd_frame [molinfo $molid get frame]
            draw_pt_vmd_frame_cursor $vmd_frame
        }
    } err]} {
        # Silently ignore
    }
}

################################################################################
# Export Functions
################################################################################

proc ::Interactions::Tabs::export_pair_timeline_csv {} {
    # Export pair timeline data to CSV file

    set interactions [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set num_frames [::Interactions::Data::get_num_frames]

    if {[llength $interactions] == 0} {
        tk_messageBox -icon warning -title "Export" \
            -message "No interaction data to export."
        return
    }

    # Get filename
    set filename [tk_getSaveFile -title "Export Pair Timeline CSV" \
        -defaultextension ".csv" \
        -filetypes {{"CSV Files" {.csv}} {"All Files" {*}}}]

    if {$filename eq ""} {
        return
    }

    # Open file
    if {[catch {open $filename w} fh]} {
        tk_messageBox -icon error -title "Export Error" \
            -message "Could not open file for writing: $filename"
        return
    }

    # Write header
    puts $fh "Pair,Type,ChainA,ResidA,ResnameA,ChainB,ResidB,ResnameB,Persistence,FramesPresent,FirstFrame,LastFrame,LongestStretch,NumSegments,PresenceVector"

    # Write data rows
    foreach interaction $interactions {
        set key [dict get $interaction key]
        set type [dict get $interaction type]
        set chainA [dict get $interaction chainA]
        set residA [dict get $interaction residA]
        set resnameA [dict get $interaction resnameA]
        set chainB [dict get $interaction chainB]
        set residB [dict get $interaction residB]
        set resnameB [dict get $interaction resnameB]
        set persistence [dict get $interaction persistence]
        set frames_present [dict get $interaction frames_present]

        set first_frame ""
        set last_frame ""
        set longest ""
        set segments ""
        set presence_str ""

        if {[dict exists $interaction first_frame]} {
            set first_frame [dict get $interaction first_frame]
        }
        if {[dict exists $interaction last_frame]} {
            set last_frame [dict get $interaction last_frame]
        }
        if {[dict exists $interaction longest_stretch]} {
            set longest [dict get $interaction longest_stretch]
        }
        if {[dict exists $interaction num_segments]} {
            set segments [dict get $interaction num_segments]
        }
        if {[dict exists $interaction presence_vector]} {
            set presence_str [join [dict get $interaction presence_vector] ""]
        }

        # Escape any commas in the key
        set key_escaped "\"$key\""

        puts $fh "$key_escaped,$type,$chainA,$residA,$resnameA,$chainB,$residB,$resnameB,$persistence,$frames_present,$first_frame,$last_frame,$longest,$segments,$presence_str"
    }

    close $fh

    tk_messageBox -icon info -title "Export Complete" \
        -message "Exported [llength $interactions] pairs to:\n$filename"
}

proc ::Interactions::Tabs::export_pair_timeline_matrix_csv {} {
    # Export pair timeline as a matrix (pairs x frames) - for detailed analysis

    set interactions [::Interactions::Data::get_filtered_interactions_for_pair_timeline]
    set num_frames [::Interactions::Data::get_num_frames]

    if {[llength $interactions] == 0 || $num_frames == 0} {
        tk_messageBox -icon warning -title "Export" \
            -message "No interaction data to export."
        return
    }

    # Get filename
    set filename [tk_getSaveFile -title "Export Pair Timeline Matrix CSV" \
        -defaultextension ".csv" \
        -filetypes {{"CSV Files" {.csv}} {"All Files" {*}}}]

    if {$filename eq ""} {
        return
    }

    if {[catch {open $filename w} fh]} {
        tk_messageBox -icon error -title "Export Error" \
            -message "Could not open file for writing: $filename"
        return
    }

    # Write header with frame numbers
    set header "Pair,Type"
    for {set f 0} {$f < $num_frames} {incr f} {
        append header ",Frame$f"
    }
    puts $fh $header

    # Write data rows
    foreach interaction $interactions {
        set label [format_pair_label $interaction]
        set type [dict get $interaction type]

        set row "\"$label\",$type"

        if {[dict exists $interaction presence_vector]} {
            set pv [dict get $interaction presence_vector]
            foreach val $pv {
                append row ",$val"
            }
        } else {
            # No presence data, fill with zeros
            for {set f 0} {$f < $num_frames} {incr f} {
                append row ",0"
            }
        }

        puts $fh $row
    }

    close $fh

    tk_messageBox -icon info -title "Export Complete" \
        -message "Exported matrix ([llength $interactions] pairs x $num_frames frames) to:\n$filename"
}

puts "Interactions::Tabs::PairTimeline module loaded"
