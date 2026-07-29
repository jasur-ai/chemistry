################################################################################
# Timeline Tab Module
# Displays interaction counts over trajectory frames
# With optional rolling average and statistics
################################################################################

namespace eval ::Interactions::Tabs {
    variable timeline_canvas ""
    variable timeline_frame ""
    variable timeline_plot ""
    variable timeline_show_rolling 0
    variable timeline_rolling_window 10
    variable timeline_stats_frame ""

    # Drill-down state
    variable timeline_selected_frame -1
    variable timeline_detail_frame ""
    variable timeline_margin_left 60
    variable timeline_margin_right 20
    variable timeline_margin_top 40
    variable timeline_margin_bottom 50
}

################################################################################
# Tab Creation
################################################################################

proc ::Interactions::Tabs::create_timeline_tab {notebook} {
    variable timeline_canvas
    variable timeline_frame
    variable timeline_stats_frame

    set tab [ttk::frame $notebook.timeline -padding 0]
    $notebook add $tab -text "Timeline"

    grid rowconfigure $tab 0 -weight 0
    grid rowconfigure $tab 1 -weight 1
    grid rowconfigure $tab 2 -weight 0
    grid rowconfigure $tab 3 -weight 0
    grid columnconfigure $tab 0 -weight 1

    # Controls frame at top
    set controls [ttk::frame $tab.controls]
    grid $controls -row 0 -column 0 -sticky ew -padx 5 -pady {5 2}

    # Type filters
    ttk::label $controls.type_lbl -text "Show:" -font BodyFont
    pack $controls.type_lbl -side left -padx {0 4}

    ttk::checkbutton $controls.hb -text "H-bonds" \
        -variable ::Interactions::Config::settings(showHbonds) \
        -command {::Interactions::Tabs::draw_timeline_plot}
    pack $controls.hb -side left -padx 2

    ttk::checkbutton $controls.salt -text "Salt" \
        -variable ::Interactions::Config::settings(showSalt) \
        -command {::Interactions::Tabs::draw_timeline_plot}
    pack $controls.salt -side left -padx 2

    ttk::checkbutton $controls.cont -text "Contacts" \
        -variable ::Interactions::Config::settings(showContacts) \
        -command {::Interactions::Tabs::draw_timeline_plot}
    pack $controls.cont -side left -padx 2

    # Separator
    ttk::separator $controls.sep1 -orient vertical
    pack $controls.sep1 -side left -fill y -padx 8 -pady 2

    # Rolling average controls
    ttk::checkbutton $controls.rolling -text "Rolling Avg" \
        -variable ::Interactions::Tabs::timeline_show_rolling \
        -command {::Interactions::Tabs::draw_timeline_plot}
    pack $controls.rolling -side left -padx {0 4}

    ttk::label $controls.win_lbl -text "Window:" -font BodyFont
    pack $controls.win_lbl -side left -padx {4 2}

    spinbox $controls.window -from 3 -to 100 -increment 1 -width 4 \
        -textvariable ::Interactions::Tabs::timeline_rolling_window \
        -font BodyFont -command {::Interactions::Tabs::draw_timeline_plot}
    pack $controls.window -side left
    bind $controls.window <Return> {::Interactions::Tabs::draw_timeline_plot}

    # Create frame for plot
    set timeline_frame [ttk::frame $tab.frame]
    grid $timeline_frame -row 1 -column 0 -sticky nsew -padx 5 -pady 5

    grid rowconfigure $timeline_frame 0 -weight 1
    grid columnconfigure $timeline_frame 0 -weight 1

    # Create canvas for plot
    set timeline_canvas [canvas $timeline_frame.canvas -bg white \
        -highlightthickness 0]
    grid $timeline_canvas -row 0 -column 0 -sticky nsew

    # Statistics frame at bottom
    set timeline_stats_frame [ttk::labelframe $tab.stats -text "Statistics" -padding 5]
    grid $timeline_stats_frame -row 2 -column 0 -sticky ew -padx 5 -pady {2 5}

    # Create stats labels (will be populated by draw_timeline_plot)
    ttk::label $timeline_stats_frame.hb_lbl -text "H-bonds:" -font BodyFont
    ttk::label $timeline_stats_frame.hb_stats -text "-" -font BodyFont -foreground "#666666"
    ttk::label $timeline_stats_frame.salt_lbl -text "Salt:" -font BodyFont
    ttk::label $timeline_stats_frame.salt_stats -text "-" -font BodyFont -foreground "#666666"
    ttk::label $timeline_stats_frame.cont_lbl -text "Contacts:" -font BodyFont
    ttk::label $timeline_stats_frame.cont_stats -text "-" -font BodyFont -foreground "#666666"

    grid $timeline_stats_frame.hb_lbl -row 0 -column 0 -sticky e -padx {0 4}
    grid $timeline_stats_frame.hb_stats -row 0 -column 1 -sticky w -padx {0 20}
    grid $timeline_stats_frame.salt_lbl -row 0 -column 2 -sticky e -padx {0 4}
    grid $timeline_stats_frame.salt_stats -row 0 -column 3 -sticky w -padx {0 20}
    grid $timeline_stats_frame.cont_lbl -row 0 -column 4 -sticky e -padx {0 4}
    grid $timeline_stats_frame.cont_stats -row 0 -column 5 -sticky w

    # Frame details panel (for drill-down)
    set timeline_detail_frame [ttk::labelframe $tab.detail -text "Frame Details (click on plot to drill down)" -padding 5]
    grid $timeline_detail_frame -row 3 -column 0 -sticky ew -padx 5 -pady {2 5}

    ttk::label $timeline_detail_frame.info -text "Click on the timeline plot to see pairs present at a specific frame" \
        -font BodyFont -foreground gray
    pack $timeline_detail_frame.info -side left

    # Bind resize
    bind $timeline_canvas <Configure> [list ::Interactions::Tabs::on_timeline_resize %w %h]

    # Bind click for drill-down
    bind $timeline_canvas <Button-1> [list ::Interactions::Tabs::on_timeline_click %x %y]

    # Bind motion for cursor tracking
    bind $timeline_canvas <Motion> [list ::Interactions::Tabs::on_timeline_motion %x %y]
    bind $timeline_canvas <Leave> [list ::Interactions::Tabs::hide_timeline_cursor]

    # Show placeholder
    show_timeline_placeholder

    return $tab
}

################################################################################
# Plot Drawing
################################################################################

proc ::Interactions::Tabs::update_timeline {} {
    variable timeline_canvas
    variable timeline_plot

    if {$timeline_canvas eq "" || ![winfo exists $timeline_canvas]} {
        return
    }

    # Get timeline data
    set hbonds [::Interactions::Data::retrieve timeline_hbonds]
    set salt [::Interactions::Data::retrieve timeline_salt]
    set contacts [::Interactions::Data::retrieve timeline_contacts]

    if {[llength $hbonds] == 0 && [llength $salt] == 0 && [llength $contacts] == 0} {
        show_timeline_placeholder
        update_timeline_stats {} {} {}
        return
    }

    hide_timeline_placeholder
    draw_timeline_plot
}

proc ::Interactions::Tabs::draw_timeline_plot {} {
    variable timeline_canvas
    variable timeline_show_rolling
    variable timeline_rolling_window

    # Clear canvas
    $timeline_canvas delete all

    # Get data
    set hbonds [::Interactions::Data::retrieve timeline_hbonds]
    set salt [::Interactions::Data::retrieve timeline_salt]
    set contacts [::Interactions::Data::retrieve timeline_contacts]

    set n_frames [llength $hbonds]
    if {$n_frames == 0} {
        update_timeline_stats {} {} {}
        return
    }

    # Guard against division by zero when n_frames == 1
    if {$n_frames == 1} {
        set n_frames_divisor 1
    } else {
        set n_frames_divisor [expr {$n_frames - 1}]
    }

    # Update statistics display
    update_timeline_stats $hbonds $salt $contacts

    # Get canvas dimensions
    set width [winfo width $timeline_canvas]
    set height [winfo height $timeline_canvas]

    if {$width < 50 || $height < 50} {
        return
    }

    # Define margins
    set margin_left 60
    set margin_right 20
    set margin_top 40
    set margin_bottom 50

    set plot_width [expr {$width - $margin_left - $margin_right}]
    set plot_height [expr {$height - $margin_top - $margin_bottom}]

    if {$plot_width < 10 || $plot_height < 10} {
        return
    }

    # Calculate ranges
    set max_val 0
    foreach val [concat $hbonds $salt $contacts] {
        if {$val > $max_val} { set max_val $val }
    }
    if {$max_val == 0} { set max_val 1 }

    # Add some headroom
    set max_val [expr {$max_val * 1.1}]

    # Draw background
    $timeline_canvas create rectangle $margin_left $margin_top \
        [expr {$margin_left + $plot_width}] [expr {$margin_top + $plot_height}] \
        -fill "#fafafa" -outline "#e0e0e0"

    # Draw grid lines
    set n_grid 5
    for {set i 0} {$i <= $n_grid} {incr i} {
        set y [expr {$margin_top + $plot_height * (1 - $i / double($n_grid))}]
        set val [expr {int($max_val * $i / $n_grid)}]

        $timeline_canvas create line $margin_left $y \
            [expr {$margin_left + $plot_width}] $y \
            -fill "#e0e0e0" -dash {2 2}

        $timeline_canvas create text [expr {$margin_left - 5}] $y \
            -text $val -anchor e -font SmallFont -fill "#666666"
    }

    # Draw X axis labels
    set x_step [expr {max(1, $n_frames / 5)}]

    for {set i 0} {$i < $n_frames} {incr i $x_step} {
        set x [expr {$margin_left + $plot_width * $i / double($n_frames_divisor)}]
        $timeline_canvas create text $x [expr {$margin_top + $plot_height + 15}] \
            -text $i -anchor n -font SmallFont -fill "#666666"
    }

    # Draw data lines
    set hbond_color [::Interactions::Theme::get_interaction_color hbond]
    set salt_color [::Interactions::Theme::get_interaction_color salt]
    set contact_color [::Interactions::Theme::get_interaction_color contact]

    # Draw H-bonds
    if {[llength $hbonds] > 0 && [::Interactions::Config::get showHbonds]} {
        draw_data_line $hbonds $margin_left $margin_top $plot_width $plot_height \
            $n_frames $max_val $hbond_color "hbond"
    }

    # Draw salt bridges
    if {[llength $salt] > 0 && [::Interactions::Config::get showSalt]} {
        draw_data_line $salt $margin_left $margin_top $plot_width $plot_height \
            $n_frames $max_val $salt_color "salt"
    }

    # Draw contacts
    if {[llength $contacts] > 0 && [::Interactions::Config::get showContacts]} {
        draw_data_line $contacts $margin_left $margin_top $plot_width $plot_height \
            $n_frames $max_val $contact_color "contact"
    }

    # Draw title
    $timeline_canvas create text [expr {$margin_left + $plot_width / 2}] 15 \
        -text "Interaction Counts Over Trajectory" -anchor n -font HeaderFont

    # Draw axis labels
    $timeline_canvas create text [expr {$margin_left + $plot_width / 2}] \
        [expr {$height - 10}] \
        -text "Frame" -anchor s -font BodyFont

    $timeline_canvas create text 15 [expr {$margin_top + $plot_height / 2}] \
        -text "Count" -anchor w -font BodyFont -angle 90

    # Draw legend
    draw_timeline_legend $margin_left $margin_top $plot_width
}

proc ::Interactions::Tabs::draw_data_line {data margin_left margin_top plot_width plot_height n_frames max_val color tag} {
    variable timeline_canvas
    variable timeline_show_rolling
    variable timeline_rolling_window

    # Guard against division by zero when n_frames == 1
    if {$n_frames == 1} {
        set n_frames_divisor 1
    } else {
        set n_frames_divisor [expr {$n_frames - 1}]
    }

    # Draw raw data line (lighter if rolling avg shown)
    set coords {}
    for {set i 0} {$i < $n_frames} {incr i} {
        set x [expr {$margin_left + $plot_width * $i / double($n_frames_divisor)}]
        set val [lindex $data $i]
        set y [expr {$margin_top + $plot_height * (1 - $val / $max_val)}]
        lappend coords $x $y
    }

    if {[llength $coords] >= 4} {
        if {$timeline_show_rolling} {
            # Draw raw line lighter
            $timeline_canvas create line $coords -fill $color -width 1 \
                -stipple gray50 -tags "${tag}_raw"

            # Compute and draw rolling average
            set rolling_data [compute_rolling_average $data $timeline_rolling_window]
            set rolling_coords {}
            for {set i 0} {$i < [llength $rolling_data]} {incr i} {
                set x [expr {$margin_left + $plot_width * $i / double($n_frames_divisor)}]
                set val [lindex $rolling_data $i]
                set y [expr {$margin_top + $plot_height * (1 - $val / $max_val)}]
                lappend rolling_coords $x $y
            }
            if {[llength $rolling_coords] >= 4} {
                $timeline_canvas create line $rolling_coords -fill $color -width 2 \
                    -smooth 1 -tags "${tag}_rolling"
            }
        } else {
            # Draw normal line
            $timeline_canvas create line $coords -fill $color -width 2 \
                -smooth 1 -tags "${tag}_line"
        }
    }
}

proc ::Interactions::Tabs::draw_timeline_legend {margin_left margin_top plot_width} {
    variable timeline_canvas
    variable timeline_show_rolling

    set hbond_color [::Interactions::Theme::get_interaction_color hbond]
    set salt_color [::Interactions::Theme::get_interaction_color salt]
    set contact_color [::Interactions::Theme::get_interaction_color contact]

    set legend_y [expr {$margin_top + 10}]
    set legend_x [expr {$margin_left + $plot_width - 100}]

    if {[::Interactions::Config::get showHbonds]} {
        $timeline_canvas create line $legend_x $legend_y \
            [expr {$legend_x + 20}] $legend_y \
            -fill $hbond_color -width 2
        $timeline_canvas create text [expr {$legend_x + 25}] $legend_y \
            -text "H-bonds" -anchor w -font SmallFont -fill $hbond_color
        incr legend_y 15
    }

    if {[::Interactions::Config::get showSalt]} {
        $timeline_canvas create line $legend_x $legend_y \
            [expr {$legend_x + 20}] $legend_y \
            -fill $salt_color -width 2
        $timeline_canvas create text [expr {$legend_x + 25}] $legend_y \
            -text "Salt bridges" -anchor w -font SmallFont -fill $salt_color
        incr legend_y 15
    }

    if {[::Interactions::Config::get showContacts]} {
        $timeline_canvas create line $legend_x $legend_y \
            [expr {$legend_x + 20}] $legend_y \
            -fill $contact_color -width 2
        $timeline_canvas create text [expr {$legend_x + 25}] $legend_y \
            -text "Contacts" -anchor w -font SmallFont -fill $contact_color
        incr legend_y 15
    }

    if {$timeline_show_rolling} {
        $timeline_canvas create text [expr {$legend_x + 10}] $legend_y \
            -text "(rolling avg)" -anchor w -font SmallFont -fill "#666666"
    }
}

################################################################################
# Rolling Average Computation
################################################################################

proc ::Interactions::Tabs::compute_rolling_average {data window} {
    set n [llength $data]
    if {$n == 0 || $window < 1} {
        return $data
    }

    # Clamp window to data length
    if {$window > $n} {
        set window $n
    }

    set result {}
    set half_win [expr {$window / 2}]

    for {set i 0} {$i < $n} {incr i} {
        # Define window bounds
        set start [expr {max(0, $i - $half_win)}]
        set end [expr {min($n - 1, $i + $half_win)}]

        # Compute average
        set sum 0.0
        set count 0
        for {set j $start} {$j <= $end} {incr j} {
            set sum [expr {$sum + [lindex $data $j]}]
            incr count
        }
        lappend result [expr {$sum / $count}]
    }

    return $result
}

################################################################################
# Statistics Display
################################################################################

proc ::Interactions::Tabs::update_timeline_stats {hbonds salt contacts} {
    variable timeline_stats_frame

    if {$timeline_stats_frame eq "" || ![winfo exists $timeline_stats_frame]} {
        return
    }

    # H-bonds stats
    if {[llength $hbonds] > 0} {
        lassign [compute_stats $hbonds] mean std min max
        $timeline_stats_frame.hb_stats configure \
            -text [format "mean=%.1f \u00B1%.1f, range=\[%d-%d\]" $mean $std $min $max]
    } else {
        $timeline_stats_frame.hb_stats configure -text "-"
    }

    # Salt bridges stats
    if {[llength $salt] > 0} {
        lassign [compute_stats $salt] mean std min max
        $timeline_stats_frame.salt_stats configure \
            -text [format "mean=%.1f \u00B1%.1f, range=\[%d-%d\]" $mean $std $min $max]
    } else {
        $timeline_stats_frame.salt_stats configure -text "-"
    }

    # Contacts stats
    if {[llength $contacts] > 0} {
        lassign [compute_stats $contacts] mean std min max
        $timeline_stats_frame.cont_stats configure \
            -text [format "mean=%.1f \u00B1%.1f, range=\[%d-%d\]" $mean $std $min $max]
    } else {
        $timeline_stats_frame.cont_stats configure -text "-"
    }
}

proc ::Interactions::Tabs::compute_stats {data} {
    set n [llength $data]
    if {$n == 0} {
        return {0 0 0 0}
    }

    # Mean
    set sum 0.0
    set min_val [lindex $data 0]
    set max_val [lindex $data 0]
    foreach v $data {
        set sum [expr {$sum + $v}]
        if {$v < $min_val} { set min_val $v }
        if {$v > $max_val} { set max_val $v }
    }
    set mean [expr {$sum / $n}]

    # Standard deviation
    set sum_sq 0.0
    foreach v $data {
        set diff [expr {$v - $mean}]
        set sum_sq [expr {$sum_sq + $diff * $diff}]
    }
    set std 0.0
    if {$n > 1} {
        set std [expr {sqrt($sum_sq / ($n - 1))}]
    }

    return [list $mean $std [expr {int($min_val)}] [expr {int($max_val)}]]
}

################################################################################
# Event Handlers
################################################################################

proc ::Interactions::Tabs::on_timeline_resize {width height} {
    # Debounce resize events
    after cancel [namespace code draw_timeline_plot]
    after 100 [namespace code draw_timeline_plot]
}

################################################################################
# Placeholder
################################################################################

proc ::Interactions::Tabs::show_timeline_placeholder {} {
    variable timeline_canvas

    if {$timeline_canvas eq "" || ![winfo exists $timeline_canvas]} {
        return
    }

    $timeline_canvas delete all
    set width [winfo width $timeline_canvas]
    set height [winfo height $timeline_canvas]

    $timeline_canvas create text [expr {$width / 2}] [expr {$height / 2}] \
        -text "No timeline data.\nRun trajectory analysis to see results." \
        -font BodyFont -fill gray -justify center -tags placeholder
}

proc ::Interactions::Tabs::hide_timeline_placeholder {} {
    variable timeline_canvas

    if {$timeline_canvas ne "" && [winfo exists $timeline_canvas]} {
        $timeline_canvas delete placeholder
    }
}

################################################################################
# Drill-Down Functionality
################################################################################

proc ::Interactions::Tabs::on_timeline_click {x y} {
    variable timeline_canvas
    variable timeline_margin_left
    variable timeline_margin_right
    variable timeline_margin_top
    variable timeline_margin_bottom
    variable timeline_selected_frame

    # Get canvas dimensions
    set width [winfo width $timeline_canvas]
    set height [winfo height $timeline_canvas]

    set plot_width [expr {$width - $timeline_margin_left - $timeline_margin_right}]
    set plot_height [expr {$height - $timeline_margin_top - $timeline_margin_bottom}]

    # Check if click is within plot area
    if {$x < $timeline_margin_left || $x > ($width - $timeline_margin_right)} {
        return
    }
    if {$y < $timeline_margin_top || $y > ($height - $timeline_margin_bottom)} {
        return
    }

    # Get number of frames
    set hbonds [::Interactions::Data::retrieve timeline_hbonds]
    set n_frames [llength $hbonds]
    if {$n_frames == 0} {
        return
    }

    # Guard against division by zero when n_frames == 1
    if {$n_frames == 1} {
        set n_frames_divisor 1
    } else {
        set n_frames_divisor [expr {$n_frames - 1}]
    }

    # Calculate frame index from x position
    set rel_x [expr {$x - $timeline_margin_left}]
    set frame_idx [expr {int($rel_x * $n_frames_divisor / double($plot_width) + 0.5)}]

    # Clamp to valid range
    if {$frame_idx < 0} { set frame_idx 0 }
    if {$frame_idx >= $n_frames} { set frame_idx [expr {$n_frames - 1}] }

    set timeline_selected_frame $frame_idx

    # Draw selection marker
    draw_frame_selection_marker $frame_idx

    # Update detail panel with pairs at this frame
    update_frame_detail_panel $frame_idx
}

proc ::Interactions::Tabs::on_timeline_motion {x y} {
    variable timeline_canvas
    variable timeline_margin_left
    variable timeline_margin_right
    variable timeline_margin_top
    variable timeline_margin_bottom

    # Get canvas dimensions
    set width [winfo width $timeline_canvas]
    set height [winfo height $timeline_canvas]

    set plot_width [expr {$width - $timeline_margin_left - $timeline_margin_right}]

    # Check if within plot area
    if {$x < $timeline_margin_left || $x > ($width - $timeline_margin_right)} {
        hide_timeline_cursor
        return
    }
    if {$y < $timeline_margin_top || $y > ($height - $timeline_margin_bottom)} {
        hide_timeline_cursor
        return
    }

    # Get number of frames
    set hbonds [::Interactions::Data::retrieve timeline_hbonds]
    set n_frames [llength $hbonds]
    if {$n_frames == 0} {
        return
    }

    # Guard against division by zero when n_frames == 1
    if {$n_frames == 1} {
        set n_frames_divisor 1
    } else {
        set n_frames_divisor [expr {$n_frames - 1}]
    }

    # Calculate frame index
    set rel_x [expr {$x - $timeline_margin_left}]
    set frame_idx [expr {int($rel_x * $n_frames_divisor / double($plot_width) + 0.5)}]
    if {$frame_idx < 0} { set frame_idx 0 }
    if {$frame_idx >= $n_frames} { set frame_idx [expr {$n_frames - 1}] }

    # Draw cursor line
    draw_timeline_cursor $x $frame_idx
}

proc ::Interactions::Tabs::draw_timeline_cursor {x frame_idx} {
    variable timeline_canvas
    variable timeline_margin_top
    variable timeline_margin_bottom

    set height [winfo height $timeline_canvas]

    # Remove old cursor
    $timeline_canvas delete cursor_line cursor_label

    # Draw vertical cursor line
    $timeline_canvas create line $x $timeline_margin_top $x [expr {$height - $timeline_margin_bottom}] \
        -fill "#999999" -dash {4 2} -tags cursor_line

    # Draw frame label
    $timeline_canvas create text $x [expr {$timeline_margin_top - 5}] \
        -text "Frame $frame_idx" -anchor s -font SmallFont -fill "#666666" -tags cursor_label
}

proc ::Interactions::Tabs::hide_timeline_cursor {} {
    variable timeline_canvas

    if {$timeline_canvas ne "" && [winfo exists $timeline_canvas]} {
        $timeline_canvas delete cursor_line cursor_label
    }
}

proc ::Interactions::Tabs::draw_frame_selection_marker {frame_idx} {
    variable timeline_canvas
    variable timeline_margin_left
    variable timeline_margin_right
    variable timeline_margin_top
    variable timeline_margin_bottom

    # Get canvas dimensions
    set width [winfo width $timeline_canvas]
    set height [winfo height $timeline_canvas]

    set plot_width [expr {$width - $timeline_margin_left - $timeline_margin_right}]

    # Get number of frames
    set hbonds [::Interactions::Data::retrieve timeline_hbonds]
    set n_frames [llength $hbonds]
    if {$n_frames == 0} {
        return
    }

    # Guard against division by zero when n_frames == 1
    if {$n_frames == 1} {
        set n_frames_divisor 1
    } else {
        set n_frames_divisor [expr {$n_frames - 1}]
    }

    # Calculate x position
    set x [expr {$timeline_margin_left + $plot_width * $frame_idx / double($n_frames_divisor)}]

    # Remove old selection marker
    $timeline_canvas delete selection_marker selection_label

    # Draw selection line
    $timeline_canvas create line $x $timeline_margin_top $x [expr {$height - $timeline_margin_bottom}] \
        -fill "#2860a0" -width 2 -tags selection_marker

    # Draw selection label with background
    set label_text "Frame $frame_idx"
    $timeline_canvas create rectangle [expr {$x - 30}] [expr {$timeline_margin_top - 18}] \
        [expr {$x + 30}] [expr {$timeline_margin_top - 2}] \
        -fill "#2860a0" -outline "" -tags selection_label
    $timeline_canvas create text $x [expr {$timeline_margin_top - 10}] \
        -text $label_text -anchor center -font SmallFont -fill white -tags selection_label
}

proc ::Interactions::Tabs::update_frame_detail_panel {frame_idx} {
    variable timeline_detail_frame

    if {$timeline_detail_frame eq "" || ![winfo exists $timeline_detail_frame]} {
        return
    }

    # Clear existing content
    foreach child [winfo children $timeline_detail_frame] {
        destroy $child
    }

    # Get pairs present at this frame
    set frame_pairs_hbonds [::Interactions::Data::retrieve frame_pairs_hbonds]
    set frame_pairs_salt [::Interactions::Data::retrieve frame_pairs_salt]
    set frame_pairs_contacts [::Interactions::Data::retrieve frame_pairs_contacts]

    # Check if per-frame data is available
    if {$frame_pairs_hbonds eq "" && $frame_pairs_salt eq "" && $frame_pairs_contacts eq ""} {
        ttk::label $timeline_detail_frame.info -text "Per-frame pair data not available. Re-run trajectory analysis." \
            -font BodyFont -foreground gray
        pack $timeline_detail_frame.info -side left
        return
    }

    # Get pair keys for this frame
    set hb_keys {}
    set salt_keys {}
    set contact_keys {}

    if {$frame_pairs_hbonds ne "" && [dict exists $frame_pairs_hbonds $frame_idx]} {
        set hb_keys [dict get $frame_pairs_hbonds $frame_idx]
    }
    if {$frame_pairs_salt ne "" && [dict exists $frame_pairs_salt $frame_idx]} {
        set salt_keys [dict get $frame_pairs_salt $frame_idx]
    }
    if {$frame_pairs_contacts ne "" && [dict exists $frame_pairs_contacts $frame_idx]} {
        set contact_keys [dict get $frame_pairs_contacts $frame_idx]
    }

    set hb_count [llength $hb_keys]
    set salt_count [llength $salt_keys]
    set contact_count [llength $contact_keys]
    set total [expr {$hb_count + $salt_count + $contact_count}]

    # Frame summary
    set summary_text "Frame $frame_idx: $total pairs ($hb_count H-bonds, $salt_count salt bridges, $contact_count contacts)"
    ttk::label $timeline_detail_frame.summary -text $summary_text -font BodyFont
    pack $timeline_detail_frame.summary -side left -padx {0 20}

    # Button to view in Pair Timeline
    ttk::button $timeline_detail_frame.view_pairs -text "View Pairs in Timeline" \
        -command [list ::Interactions::Tabs::view_frame_pairs_in_timeline $frame_idx]
    pack $timeline_detail_frame.view_pairs -side left -padx 5

    # Button to jump VMD to this frame
    ttk::button $timeline_detail_frame.goto_frame -text "Go to Frame in VMD" \
        -command [list ::Interactions::Tabs::goto_vmd_frame $frame_idx]
    pack $timeline_detail_frame.goto_frame -side left -padx 5

    # Dropdown to show individual pairs
    if {$total > 0} {
        ttk::separator $timeline_detail_frame.sep -orient vertical
        pack $timeline_detail_frame.sep -side left -fill y -padx 10 -pady 2

        ttk::label $timeline_detail_frame.pairs_lbl -text "Pairs:" -font BodyFont
        pack $timeline_detail_frame.pairs_lbl -side left -padx {0 4}

        # Build list of pairs for combobox
        set pair_list {}
        foreach key $hb_keys {
            lappend pair_list "\[H\] $key"
        }
        foreach key $salt_keys {
            lappend pair_list "\[S\] $key"
        }
        foreach key $contact_keys {
            lappend pair_list "\[C\] $key"
        }

        # Limit to first 50 for display
        if {[llength $pair_list] > 50} {
            set pair_list [lrange $pair_list 0 49]
            lappend pair_list "... and [expr {$total - 50}] more"
        }

        ttk::combobox $timeline_detail_frame.pairs -values $pair_list \
            -state readonly -width 30 -font BodyFont
        pack $timeline_detail_frame.pairs -side left -padx 2

        if {[llength $pair_list] > 0} {
            $timeline_detail_frame.pairs current 0
        }
    }
}

proc ::Interactions::Tabs::view_frame_pairs_in_timeline {frame_idx} {
    # Switch to Pair Timeline tab - it will show all pairs and user can see which are present at this frame

    set notebook [::Interactions::GUI::get_notebook]
    if {$notebook ne "" && [winfo exists $notebook]} {
        foreach tab [$notebook tabs] {
            if {[string match "*pair_timeline*" $tab]} {
                $notebook select $tab
                break
            }
        }
    }
}

proc ::Interactions::Tabs::goto_vmd_frame {frame_idx} {
    # Jump VMD to the specified frame
    if {[catch {
        set molid [::Interactions::Input::get_selected_molid]
        if {$molid >= 0} {
            # Get the actual frame number (frame_idx is relative to analysis range)
            set frame_start [::Interactions::Data::retrieve frame_start]
            set actual_frame [expr {$frame_start + $frame_idx}]
            animate goto $actual_frame
            puts "VMD: Jumped to frame $actual_frame"
        }
    } err]} {
        puts "Could not change VMD frame: $err"
    }
}

################################################################################
# Canvas Accessor
################################################################################

proc ::Interactions::Tabs::get_timeline_canvas {} {
    variable timeline_canvas
    return $timeline_canvas
}

puts "Interactions::Tabs::Timeline module loaded"
