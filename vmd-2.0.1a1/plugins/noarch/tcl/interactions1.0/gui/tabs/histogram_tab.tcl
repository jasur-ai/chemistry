################################################################################
# Histogram Tab Module
# Displays distribution histograms with optional KDE overlay
################################################################################

namespace eval ::Interactions::Tabs {
    variable histogram_canvas ""
    variable histogram_frame ""
    variable histogram_data_mode "persistence"
    variable histogram_show_kde 1
    variable histogram_num_bins 20
}

################################################################################
# Tab Creation
################################################################################

proc ::Interactions::Tabs::create_histogram_tab {notebook} {
    variable histogram_canvas
    variable histogram_frame

    set tab [ttk::frame $notebook.histogram -padding 0]
    $notebook add $tab -text "Histogram"

    grid rowconfigure $tab 0 -weight 0
    grid rowconfigure $tab 1 -weight 1
    grid columnconfigure $tab 0 -weight 1

    # Controls frame at top
    set controls [ttk::frame $tab.controls]
    grid $controls -row 0 -column 0 -sticky ew -padx 5 -pady {5 2}

    # Data mode selector
    ttk::label $controls.mode_lbl -text "Data:" -font BodyFont
    pack $controls.mode_lbl -side left -padx {0 4}

    ttk::combobox $controls.mode -textvariable ::Interactions::Tabs::histogram_data_mode \
        -values {persistence counts} -state readonly -width 12 -font BodyFont
    pack $controls.mode -side left -padx {0 12}
    bind $controls.mode <<ComboboxSelected>> {::Interactions::Tabs::draw_histogram}

    # Number of bins
    ttk::label $controls.bins_lbl -text "Bins:" -font BodyFont
    pack $controls.bins_lbl -side left -padx {0 4}

    spinbox $controls.bins -from 5 -to 100 -increment 5 -width 4 \
        -textvariable ::Interactions::Tabs::histogram_num_bins \
        -font BodyFont -command {::Interactions::Tabs::draw_histogram}
    pack $controls.bins -side left -padx {0 12}
    bind $controls.bins <Return> {::Interactions::Tabs::draw_histogram}

    # KDE checkbox
    ttk::checkbutton $controls.kde -text "Show KDE" \
        -variable ::Interactions::Tabs::histogram_show_kde \
        -command {::Interactions::Tabs::draw_histogram}
    pack $controls.kde -side left -padx {0 12}

    # Type filters
    ttk::separator $controls.sep -orient vertical
    pack $controls.sep -side left -fill y -padx 8 -pady 2

    ttk::label $controls.type_lbl -text "Types:" -font BodyFont
    pack $controls.type_lbl -side left -padx {0 4}

    ttk::checkbutton $controls.hb -text "H-bonds" \
        -variable ::Interactions::Config::settings(showHbonds) \
        -command {::Interactions::Tabs::draw_histogram}
    pack $controls.hb -side left -padx 2

    ttk::checkbutton $controls.salt -text "Salt" \
        -variable ::Interactions::Config::settings(showSalt) \
        -command {::Interactions::Tabs::draw_histogram}
    pack $controls.salt -side left -padx 2

    ttk::checkbutton $controls.cont -text "Contacts" \
        -variable ::Interactions::Config::settings(showContacts) \
        -command {::Interactions::Tabs::draw_histogram}
    pack $controls.cont -side left -padx 2

    # Create frame for histogram canvas
    set histogram_frame [ttk::frame $tab.frame]
    grid $histogram_frame -row 1 -column 0 -sticky nsew -padx 5 -pady 5

    grid rowconfigure $histogram_frame 0 -weight 1
    grid columnconfigure $histogram_frame 0 -weight 1

    # Histogram canvas
    set histogram_canvas [canvas $histogram_frame.canvas -bg white \
        -highlightthickness 0]
    grid $histogram_canvas -row 0 -column 0 -sticky nsew

    # Bind resize
    bind $histogram_canvas <Configure> [list ::Interactions::Tabs::on_histogram_resize %w %h]

    # Show placeholder
    show_histogram_placeholder

    return $tab
}

################################################################################
# Histogram Drawing
################################################################################

proc ::Interactions::Tabs::draw_histogram {} {
    variable histogram_canvas
    variable histogram_data_mode
    variable histogram_show_kde
    variable histogram_num_bins

    if {$histogram_canvas eq "" || ![winfo exists $histogram_canvas]} {
        return
    }

    # Get data based on mode
    if {$histogram_data_mode eq "persistence"} {
        set values [get_persistence_values]
        set x_label "Persistence (%)"
        set title "Persistence Distribution"
    } else {
        set values [get_count_values]
        set x_label "Interaction Count"
        set title "Per-Frame Count Distribution"
    }

    if {[llength $values] == 0} {
        show_histogram_placeholder
        return
    }

    hide_histogram_placeholder

    # Clear canvas
    $histogram_canvas delete all

    # Get canvas dimensions
    set width [winfo width $histogram_canvas]
    set height [winfo height $histogram_canvas]

    if {$width < 100 || $height < 100} {
        return
    }

    # Define margins
    set margin_left 70
    set margin_right 30
    set margin_top 50
    set margin_bottom 60

    set plot_width [expr {$width - $margin_left - $margin_right}]
    set plot_height [expr {$height - $margin_top - $margin_bottom}]

    if {$plot_width < 50 || $plot_height < 50} {
        return
    }

    # Calculate histogram bins
    set num_bins $histogram_num_bins
    lassign [compute_histogram $values $num_bins] bin_counts bin_edges

    # Find max count for y-axis scaling
    set max_count 0
    foreach count $bin_counts {
        if {$count > $max_count} { set max_count $count }
    }
    if {$max_count == 0} { set max_count 1 }

    # Add headroom
    set max_count [expr {$max_count * 1.15}]

    set min_val [lindex $bin_edges 0]
    set max_val [lindex $bin_edges end]
    set val_range [expr {$max_val - $min_val}]
    if {$val_range == 0} { set val_range 1 }

    # Draw background
    $histogram_canvas create rectangle $margin_left $margin_top \
        [expr {$margin_left + $plot_width}] [expr {$margin_top + $plot_height}] \
        -fill "#fafafa" -outline "#e0e0e0"

    # Draw grid lines (horizontal)
    set n_grid 5
    for {set i 0} {$i <= $n_grid} {incr i} {
        set y [expr {$margin_top + $plot_height * (1 - $i / double($n_grid))}]
        set val [expr {int($max_count * $i / $n_grid)}]

        $histogram_canvas create line $margin_left $y \
            [expr {$margin_left + $plot_width}] $y \
            -fill "#e0e0e0" -dash {2 2}

        $histogram_canvas create text [expr {$margin_left - 5}] $y \
            -text $val -anchor e -font SmallFont -fill "#666666"
    }

    # Draw histogram bars
    set bar_color [::Interactions::Theme::get_interaction_color hbond]
    set n_bins [llength $bin_counts]
    set bar_width [expr {$plot_width / double($n_bins)}]

    for {set i 0} {$i < $n_bins} {incr i} {
        set count [lindex $bin_counts $i]
        set x1 [expr {$margin_left + $i * $bar_width}]
        set x2 [expr {$x1 + $bar_width - 1}]
        set y2 [expr {$margin_top + $plot_height}]
        set y1 [expr {$y2 - ($plot_height * $count / $max_count)}]

        $histogram_canvas create rectangle $x1 $y1 $x2 $y2 \
            -fill "#4a90d9" -outline "#2d5aa0" -tags bar
    }

    # Draw KDE overlay if enabled
    if {$histogram_show_kde && [llength $values] > 1} {
        set kde_points [compute_kde $values $min_val $max_val 100]

        # Scale KDE to match histogram
        set kde_max 0
        foreach {x y} $kde_points {
            if {$y > $kde_max} { set kde_max $y }
        }

        if {$kde_max > 0} {
            # Scale factor: KDE area should roughly match histogram
            set scale_factor [expr {$max_count * 0.8 / $kde_max}]

            set coords {}
            foreach {x y} $kde_points {
                set px [expr {$margin_left + ($x - $min_val) / $val_range * $plot_width}]
                set py [expr {$margin_top + $plot_height - ($y * $scale_factor / $max_count * $plot_height)}]
                lappend coords $px $py
            }

            if {[llength $coords] >= 4} {
                $histogram_canvas create line $coords \
                    -fill "#d9534f" -width 2 -smooth 1 -tags kde
            }
        }
    }

    # Draw X axis labels
    set x_steps 5
    for {set i 0} {$i <= $x_steps} {incr i} {
        set x [expr {$margin_left + $plot_width * $i / double($x_steps)}]
        set val [expr {$min_val + $val_range * $i / double($x_steps)}]

        $histogram_canvas create text $x [expr {$margin_top + $plot_height + 15}] \
            -text [format "%.1f" $val] -anchor n -font SmallFont -fill "#666666"
    }

    # Draw title
    $histogram_canvas create text [expr {$margin_left + $plot_width / 2}] 20 \
        -text $title -anchor n -font HeaderFont

    # Draw axis labels
    $histogram_canvas create text [expr {$margin_left + $plot_width / 2}] \
        [expr {$height - 10}] \
        -text $x_label -anchor s -font BodyFont

    $histogram_canvas create text 15 [expr {$margin_top + $plot_height / 2}] \
        -text "Frequency" -anchor w -font BodyFont -angle 90

    # Draw legend if KDE shown
    if {$histogram_show_kde} {
        set legend_x [expr {$margin_left + $plot_width - 80}]
        set legend_y [expr {$margin_top + 15}]

        $histogram_canvas create rectangle [expr {$legend_x - 5}] [expr {$legend_y - 10}] \
            [expr {$legend_x + 75}] [expr {$legend_y + 30}] \
            -fill white -outline "#cccccc"

        $histogram_canvas create rectangle $legend_x $legend_y \
            [expr {$legend_x + 15}] [expr {$legend_y + 10}] \
            -fill "#4a90d9" -outline "#2d5aa0"
        $histogram_canvas create text [expr {$legend_x + 20}] [expr {$legend_y + 5}] \
            -text "Histogram" -anchor w -font SmallFont

        $histogram_canvas create line $legend_x [expr {$legend_y + 20}] \
            [expr {$legend_x + 15}] [expr {$legend_y + 20}] \
            -fill "#d9534f" -width 2
        $histogram_canvas create text [expr {$legend_x + 20}] [expr {$legend_y + 20}] \
            -text "KDE" -anchor w -font SmallFont
    }
}

################################################################################
# Data Extraction
################################################################################

proc ::Interactions::Tabs::get_persistence_values {} {
    # Get persistence values from filtered interactions
    set interactions [::Interactions::Data::retrieve interactions]
    set values {}

    set show_hb [::Interactions::Config::get showHbonds]
    set show_salt [::Interactions::Config::get showSalt]
    set show_cont [::Interactions::Config::get showContacts]

    foreach interaction $interactions {
        set type [dict get $interaction type]

        # Apply type filter
        if {$type eq "hbond" && !$show_hb} continue
        if {$type eq "salt" && !$show_salt} continue
        if {$type eq "contact" && !$show_cont} continue

        if {[dict exists $interaction persistence]} {
            lappend values [dict get $interaction persistence]
        }
    }

    return $values
}

proc ::Interactions::Tabs::get_count_values {} {
    # Get per-frame count values from timeline data
    set hbonds [::Interactions::Data::retrieve timeline_hbonds]
    set salt [::Interactions::Data::retrieve timeline_salt]
    set contacts [::Interactions::Data::retrieve timeline_contacts]

    set show_hb [::Interactions::Config::get showHbonds]
    set show_salt [::Interactions::Config::get showSalt]
    set show_cont [::Interactions::Config::get showContacts]

    set values {}
    set n_frames [llength $hbonds]

    for {set i 0} {$i < $n_frames} {incr i} {
        set total 0
        if {$show_hb} {
            set total [expr {$total + [lindex $hbonds $i]}]
        }
        if {$show_salt} {
            set total [expr {$total + [lindex $salt $i]}]
        }
        if {$show_cont} {
            set total [expr {$total + [lindex $contacts $i]}]
        }
        lappend values $total
    }

    return $values
}

################################################################################
# Histogram Computation
################################################################################

proc ::Interactions::Tabs::compute_histogram {values num_bins} {
    # Compute histogram bin counts and edges
    if {[llength $values] == 0} {
        return {{} {}}
    }

    # Find min/max
    set min_val [lindex $values 0]
    set max_val [lindex $values 0]
    foreach v $values {
        if {$v < $min_val} { set min_val $v }
        if {$v > $max_val} { set max_val $v }
    }

    # Handle case where all values are the same
    if {$min_val == $max_val} {
        set min_val [expr {$min_val - 0.5}]
        set max_val [expr {$max_val + 0.5}]
    }

    # Compute bin width and edges
    set bin_width [expr {($max_val - $min_val) / double($num_bins)}]

    set bin_edges {}
    for {set i 0} {$i <= $num_bins} {incr i} {
        lappend bin_edges [expr {$min_val + $i * $bin_width}]
    }

    # Initialize counts
    set bin_counts {}
    for {set i 0} {$i < $num_bins} {incr i} {
        lappend bin_counts 0
    }

    # Count values in each bin
    foreach v $values {
        set bin_idx [expr {int(($v - $min_val) / $bin_width)}]
        # Handle edge case for max value
        if {$bin_idx >= $num_bins} {
            set bin_idx [expr {$num_bins - 1}]
        }
        if {$bin_idx < 0} {
            set bin_idx 0
        }
        lset bin_counts $bin_idx [expr {[lindex $bin_counts $bin_idx] + 1}]
    }

    return [list $bin_counts $bin_edges]
}

################################################################################
# KDE Computation (Gaussian Kernel)
################################################################################

proc ::Interactions::Tabs::compute_kde {values min_val max_val num_points} {
    # Compute Kernel Density Estimation using Gaussian kernel
    # Uses Silverman's rule of thumb for bandwidth

    set n [llength $values]
    if {$n < 2} {
        return {}
    }

    # Calculate mean and standard deviation
    set sum 0.0
    foreach v $values {
        set sum [expr {$sum + $v}]
    }
    set mean [expr {$sum / $n}]

    set sum_sq 0.0
    foreach v $values {
        set diff [expr {$v - $mean}]
        set sum_sq [expr {$sum_sq + $diff * $diff}]
    }
    set std [expr {sqrt($sum_sq / ($n - 1))}]

    if {$std == 0} {
        set std 1.0
    }

    # Silverman's rule of thumb for bandwidth
    set h [expr {1.06 * $std * pow($n, -0.2)}]
    if {$h == 0} {
        set h 1.0
    }

    # Generate evaluation points
    set step [expr {($max_val - $min_val) / double($num_points - 1)}]
    set result {}

    for {set i 0} {$i < $num_points} {incr i} {
        set x [expr {$min_val + $i * $step}]

        # Sum of Gaussian kernels
        set density 0.0
        foreach v $values {
            set u [expr {($x - $v) / $h}]
            # Gaussian kernel: (1/sqrt(2*pi)) * exp(-0.5 * u^2)
            set kernel [expr {0.3989422804 * exp(-0.5 * $u * $u)}]
            set density [expr {$density + $kernel}]
        }
        set density [expr {$density / ($n * $h)}]

        lappend result $x $density
    }

    return $result
}

################################################################################
# Event Handlers
################################################################################

proc ::Interactions::Tabs::on_histogram_resize {width height} {
    after cancel [namespace code draw_histogram]
    after 100 [namespace code draw_histogram]
}

################################################################################
# Placeholder
################################################################################

proc ::Interactions::Tabs::show_histogram_placeholder {} {
    variable histogram_canvas

    if {$histogram_canvas eq "" || ![winfo exists $histogram_canvas]} {
        return
    }

    $histogram_canvas delete all
    set width [winfo width $histogram_canvas]
    set height [winfo height $histogram_canvas]

    $histogram_canvas create text [expr {$width / 2}] [expr {$height / 2}] \
        -text "No histogram data.\nRun trajectory analysis to see results." \
        -font BodyFont -fill gray -justify center -tags placeholder
}

proc ::Interactions::Tabs::hide_histogram_placeholder {} {
    variable histogram_canvas

    if {$histogram_canvas ne "" && [winfo exists $histogram_canvas]} {
        $histogram_canvas delete placeholder
    }
}

################################################################################
# Canvas Accessor
################################################################################

proc ::Interactions::Tabs::get_histogram_canvas {} {
    variable histogram_canvas
    return $histogram_canvas
}

################################################################################
# Update function (called after analysis)
################################################################################

proc ::Interactions::Tabs::update_histogram {} {
    draw_histogram
}

puts "Interactions::Tabs::Histogram module loaded"
