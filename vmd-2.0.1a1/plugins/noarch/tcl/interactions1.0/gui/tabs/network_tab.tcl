################################################################################
# Bipartite Network Tab Module
# Displays interactions as a bipartite network diagram
################################################################################

namespace eval ::Interactions::Tabs {
    variable network_canvas ""
    variable network_frame ""

    # Network display state
    variable network_zoom 1.0
    variable network_pan_x 0
    variable network_pan_y 0

    # Node data for hover/click
    variable network_nodes_a {}
    variable network_nodes_b {}
    variable network_edges {}

    # Layout settings
    variable network_layout "columns"  ;# columns, rows, circular, orbit, tripartite
    variable network_node_size "degree" ;# fixed, degree
    variable network_edge_style "curved" ;# straight, curved
    variable network_node_color "chain" ;# chain, segname
    variable network_edge_color "type"  ;# type, viridis, hot, rainbow, blues, grayscale

    # Orbit layout specific settings
    variable orbit_inner_radius 0.2    ;# Inner circle radius as fraction of available space (0.1-0.5)
    variable orbit_outer_radius 0.7    ;# Outer circle radius as fraction of available space (0.3-0.9)
    variable orbit_controls_frame ""   ;# Frame for orbit-specific controls
}

################################################################################
# Tab Creation
################################################################################

proc ::Interactions::Tabs::create_network_tab {notebook} {
    variable network_canvas
    variable network_frame

    set tab [ttk::frame $notebook.network -padding 0]
    $notebook add $tab -text "Network"

    grid rowconfigure $tab 0 -weight 0
    grid rowconfigure $tab 1 -weight 0  ;# Orbit controls row
    grid rowconfigure $tab 2 -weight 1
    grid columnconfigure $tab 0 -weight 1

    # Controls frame
    set controls [ttk::frame $tab.controls]
    grid $controls -row 0 -column 0 -sticky ew -padx 5 -pady {5 2}

    # Layout selector
    ttk::label $controls.layout_lbl -text "Layout:" -font BodyFont
    pack $controls.layout_lbl -side left -padx {0 4}

    ttk::combobox $controls.layout -textvariable ::Interactions::Tabs::network_layout \
        -values {columns rows circular orbit tripartite} -state readonly -width 10 -font BodyFont
    pack $controls.layout -side left -padx {0 12}
    bind $controls.layout <<ComboboxSelected>> {::Interactions::Tabs::on_layout_changed}

    # Node size selector
    ttk::label $controls.size_lbl -text "Node size:" -font BodyFont
    pack $controls.size_lbl -side left -padx {0 4}

    ttk::combobox $controls.size -textvariable ::Interactions::Tabs::network_node_size \
        -values {fixed degree} -state readonly -width 8 -font BodyFont
    pack $controls.size -side left -padx {0 12}
    bind $controls.size <<ComboboxSelected>> {::Interactions::Tabs::draw_network}

    # Edge style selector
    ttk::label $controls.edge_lbl -text "Edges:" -font BodyFont
    pack $controls.edge_lbl -side left -padx {0 4}

    ttk::combobox $controls.edge -textvariable ::Interactions::Tabs::network_edge_style \
        -values {straight curved} -state readonly -width 8 -font BodyFont
    pack $controls.edge -side left -padx {0 12}
    bind $controls.edge <<ComboboxSelected>> {::Interactions::Tabs::draw_network}

    # Node color selector
    ttk::label $controls.color_lbl -text "Nodes:" -font BodyFont
    pack $controls.color_lbl -side left -padx {0 4}

    ttk::combobox $controls.color -textvariable ::Interactions::Tabs::network_node_color \
        -values {chain segname} -state readonly -width 8 -font BodyFont
    pack $controls.color -side left -padx {0 12}
    bind $controls.color <<ComboboxSelected>> {::Interactions::Tabs::draw_network}

    # Edge color selector
    ttk::label $controls.edgecolor_lbl -text "Edge color:" -font BodyFont
    pack $controls.edgecolor_lbl -side left -padx {0 4}

    ttk::combobox $controls.edgecolor -textvariable ::Interactions::Tabs::network_edge_color \
        -values {type viridis hot rainbow blues grayscale} -state readonly -width 8 -font BodyFont
    pack $controls.edgecolor -side left -padx {0 12}
    bind $controls.edgecolor <<ComboboxSelected>> {::Interactions::Tabs::draw_network}

    # Type filters
    ttk::separator $controls.sep1 -orient vertical
    pack $controls.sep1 -side left -fill y -padx 12 -pady 2

    ttk::label $controls.show_lbl -text "Show:" -font BodyFont
    pack $controls.show_lbl -side left -padx {0 4}

    ttk::checkbutton $controls.hb -text "H-bonds" \
        -variable ::Interactions::Config::settings(showHbonds) \
        -command {::Interactions::Tabs::draw_network}
    pack $controls.hb -side left -padx 4

    ttk::checkbutton $controls.salt -text "Salt" \
        -variable ::Interactions::Config::settings(showSalt) \
        -command {::Interactions::Tabs::draw_network}
    pack $controls.salt -side left -padx 4

    ttk::checkbutton $controls.cont -text "Contacts" \
        -variable ::Interactions::Config::settings(showContacts) \
        -command {::Interactions::Tabs::draw_network}
    pack $controls.cont -side left -padx 4

    # Orbit layout controls (initially hidden)
    variable orbit_controls_frame
    set orbit_controls_frame [ttk::frame $tab.orbit_controls]
    # Don't grid it yet - will be shown/hidden based on layout selection

    ttk::label $orbit_controls_frame.inner_lbl -text "Inner radius:" -font BodyFont
    pack $orbit_controls_frame.inner_lbl -side left -padx {5 4}

    ttk::scale $orbit_controls_frame.inner_scale -from 0.1 -to 0.5 -length 100 \
        -orient horizontal -variable ::Interactions::Tabs::orbit_inner_radius \
        -command {::Interactions::Tabs::on_orbit_radius_changed}
    pack $orbit_controls_frame.inner_scale -side left -padx {0 4}

    ttk::label $orbit_controls_frame.inner_val -textvariable ::Interactions::Tabs::orbit_inner_radius \
        -font SmallFont -width 4
    pack $orbit_controls_frame.inner_val -side left -padx {0 12}

    ttk::label $orbit_controls_frame.outer_lbl -text "Outer radius:" -font BodyFont
    pack $orbit_controls_frame.outer_lbl -side left -padx {0 4}

    ttk::scale $orbit_controls_frame.outer_scale -from 0.3 -to 0.9 -length 100 \
        -orient horizontal -variable ::Interactions::Tabs::orbit_outer_radius \
        -command {::Interactions::Tabs::on_orbit_radius_changed}
    pack $orbit_controls_frame.outer_scale -side left -padx {0 4}

    ttk::label $orbit_controls_frame.outer_val -textvariable ::Interactions::Tabs::orbit_outer_radius \
        -font SmallFont -width 4
    pack $orbit_controls_frame.outer_val -side left -padx {0 5}

    # Canvas frame
    set network_frame [ttk::frame $tab.frame]
    grid $network_frame -row 2 -column 0 -sticky nsew -padx 5 -pady 5

    grid rowconfigure $network_frame 0 -weight 1
    grid columnconfigure $network_frame 0 -weight 1

    # Network canvas
    set network_canvas [canvas $network_frame.canvas -bg white -highlightthickness 0]

    set vsb [ttk::scrollbar $network_frame.vsb -orient vertical \
        -command "$network_canvas yview"]
    set hsb [ttk::scrollbar $network_frame.hsb -orient horizontal \
        -command "$network_canvas xview"]

    $network_canvas configure -yscrollcommand "$vsb set" -xscrollcommand "$hsb set"

    grid $network_canvas -row 0 -column 0 -sticky nsew
    grid $vsb -row 0 -column 1 -sticky ns
    grid $hsb -row 1 -column 0 -sticky ew

    # Bindings
    bind $network_canvas <Configure> [list ::Interactions::Tabs::on_network_resize %w %h]
    bind $network_canvas <Motion> [list ::Interactions::Tabs::on_network_motion %x %y]
    bind $network_canvas <Leave> [list ::Interactions::Tabs::hide_network_tooltip]
    bind $network_canvas <ButtonPress-2> [list ::Interactions::Tabs::on_network_pan_start %x %y]
    bind $network_canvas <B2-Motion> [list ::Interactions::Tabs::on_network_pan_move %x %y]
    bind $network_canvas <MouseWheel> [list ::Interactions::Tabs::on_network_mousewheel %D]

    # Show placeholder
    show_network_placeholder

    return $tab
}

################################################################################
# Network Drawing
################################################################################

proc ::Interactions::Tabs::draw_network {} {
    variable network_canvas
    variable network_layout
    variable network_nodes_a
    variable network_nodes_b
    variable network_edges

    if {$network_canvas eq "" || ![winfo exists $network_canvas]} {
        return
    }

    # Get data
    set interactions [::Interactions::Data::retrieve interactions]
    set resinfo_a [::Interactions::Data::retrieve resinfo_a]
    set resinfo_b [::Interactions::Data::retrieve resinfo_b]
    set residues_a [::Interactions::Data::retrieve residues_a]
    set residues_b [::Interactions::Data::retrieve residues_b]

    if {[llength $interactions] == 0} {
        show_network_placeholder
        return
    }

    hide_network_placeholder
    $network_canvas delete all

    # Build filtered interaction list and calculate degrees
    set filtered_interactions [get_filtered_network_interactions $interactions]

    if {[llength $filtered_interactions] == 0} {
        show_network_placeholder
        return
    }

    # Calculate node degrees
    array set degree_a {}
    array set degree_b {}

    foreach int $filtered_interactions {
        set key_a "[dict get $int chainA]:[dict get $int residA]"
        set key_b "[dict get $int chainB]:[dict get $int residB]"

        if {![info exists degree_a($key_a)]} { set degree_a($key_a) 0 }
        if {![info exists degree_b($key_b)]} { set degree_b($key_b) 0 }

        incr degree_a($key_a)
        incr degree_b($key_b)
    }

    # Build unique node lists with degrees
    set network_nodes_a {}
    set network_nodes_b {}

    foreach key [lsort [array names degree_a]] {
        lassign [split $key ":"] chain resid
        # Find resname and segname from interactions
        set resname ""
        set segname ""
        foreach int $filtered_interactions {
            if {[dict get $int chainA] eq $chain && [dict get $int residA] eq $resid} {
                set resname [dict get $int resnameA]
                if {[dict exists $int segnameA]} {
                    set segname [dict get $int segnameA]
                }
                break
            }
        }
        lappend network_nodes_a [list $key $chain $resid $resname $segname $degree_a($key)]
    }

    foreach key [lsort [array names degree_b]] {
        lassign [split $key ":"] chain resid
        set resname ""
        set segname ""
        foreach int $filtered_interactions {
            if {[dict get $int chainB] eq $chain && [dict get $int residB] eq $resid} {
                set resname [dict get $int resnameB]
                if {[dict exists $int segnameB]} {
                    set segname [dict get $int segnameB]
                }
                break
            }
        }
        lappend network_nodes_b [list $key $chain $resid $resname $segname $degree_b($key)]
    }

    # Store edges
    set network_edges $filtered_interactions

    # Draw based on layout
    switch $network_layout {
        "columns" { draw_network_columns }
        "rows" { draw_network_rows }
        "circular" { draw_network_circular }
        "orbit" { draw_network_orbit }
        "tripartite" { draw_network_tripartite }
        default { draw_network_columns }
    }
}

proc ::Interactions::Tabs::get_filtered_network_interactions {interactions} {
    set filtered {}

    set show_hbonds [::Interactions::Config::get showHbonds]
    set show_salt [::Interactions::Config::get showSalt]
    set show_contacts [::Interactions::Config::get showContacts]
    set pers_min [::Interactions::Config::get persistenceMin]
    set pers_max [::Interactions::Config::get persistenceMax]

    foreach int $interactions {
        set type [dict get $int type]

        if {$type eq "hbond" && !$show_hbonds} continue
        if {$type eq "salt" && !$show_salt} continue
        if {$type eq "contact" && !$show_contacts} continue

        if {[dict exists $int persistence]} {
            set pers [dict get $int persistence]
            if {$pers < $pers_min || $pers > $pers_max} continue
        }

        lappend filtered $int
    }

    return $filtered
}

################################################################################
# Column Layout (Bipartite)
################################################################################

proc ::Interactions::Tabs::draw_network_columns {} {
    variable network_canvas
    variable network_nodes_a
    variable network_nodes_b
    variable network_edges
    variable network_node_size
    variable network_edge_style

    set width [winfo width $network_canvas]
    set height [winfo height $network_canvas]

    if {$width < 100 || $height < 100} return

    set margin 80
    set col_a_x $margin
    set col_b_x [expr {$width - $margin}]

    set n_a [llength $network_nodes_a]
    set n_b [llength $network_nodes_b]

    if {$n_a == 0 || $n_b == 0} return

    # Calculate vertical spacing
    set avail_height [expr {$height - 2 * $margin}]
    set spacing_a [expr {$n_a > 1 ? double($avail_height) / ($n_a - 1) : 0}]
    set spacing_b [expr {$n_b > 1 ? double($avail_height) / ($n_b - 1) : 0}]

    # Calculate max degree for scaling (degree is now at index 5)
    set max_degree 1
    foreach node $network_nodes_a {
        set deg [lindex $node 5]
        if {$deg > $max_degree} { set max_degree $deg }
    }
    foreach node $network_nodes_b {
        set deg [lindex $node 5]
        if {$deg > $max_degree} { set max_degree $deg }
    }

    # Build position lookup
    array set pos_a {}
    array set pos_b {}

    # Draw Selection A nodes (left column)
    set y $margin
    foreach node $network_nodes_a {
        lassign $node key chain resid resname segname degree

        set radius [get_node_radius $degree $max_degree]
        set color [get_node_color $chain $segname]

        set pos_a($key) [list $col_a_x $y]

        $network_canvas create oval \
            [expr {$col_a_x - $radius}] [expr {$y - $radius}] \
            [expr {$col_a_x + $radius}] [expr {$y + $radius}] \
            -fill $color -outline "#333333" -width 1 \
            -tags [list node node_a "node_$key"]

        # Label
        $network_canvas create text [expr {$col_a_x - $radius - 5}] $y \
            -text "${resname}${resid}" -anchor e -font SmallFont -fill "#333333" \
            -tags [list label "label_$key"]

        set y [expr {$y + $spacing_a}]
    }

    # Draw Selection B nodes (right column)
    set y $margin
    foreach node $network_nodes_b {
        lassign $node key chain resid resname segname degree

        set radius [get_node_radius $degree $max_degree]
        set color [get_node_color $chain $segname]

        set pos_b($key) [list $col_b_x $y]

        $network_canvas create oval \
            [expr {$col_b_x - $radius}] [expr {$y - $radius}] \
            [expr {$col_b_x + $radius}] [expr {$y + $radius}] \
            -fill $color -outline "#333333" -width 1 \
            -tags [list node node_b "node_$key"]

        # Label
        $network_canvas create text [expr {$col_b_x + $radius + 5}] $y \
            -text "${resname}${resid}" -anchor w -font SmallFont -fill "#333333" \
            -tags [list label "label_$key"]

        set y [expr {$y + $spacing_b}]
    }

    # Draw edges
    draw_network_edges pos_a pos_b $col_a_x $col_b_x

    # Column headers
    $network_canvas create text $col_a_x [expr {$margin - 30}] \
        -text "Selection A" -font BodyFont -anchor s -fill "#666666"
    $network_canvas create text $col_b_x [expr {$margin - 30}] \
        -text "Selection B" -font BodyFont -anchor s -fill "#666666"

    # Configure scroll region
    set total_height [expr {max($height, $margin + $n_a * $spacing_a + $margin, $margin + $n_b * $spacing_b + $margin)}]
    $network_canvas configure -scrollregion [list 0 0 $width $total_height]
}

################################################################################
# Row Layout
################################################################################

proc ::Interactions::Tabs::draw_network_rows {} {
    variable network_canvas
    variable network_nodes_a
    variable network_nodes_b
    variable network_edges
    variable network_node_size

    set width [winfo width $network_canvas]
    set height [winfo height $network_canvas]

    if {$width < 100 || $height < 100} return

    set margin 80
    set row_a_y $margin
    set row_b_y [expr {$height - $margin}]

    set n_a [llength $network_nodes_a]
    set n_b [llength $network_nodes_b]

    if {$n_a == 0 || $n_b == 0} return

    set avail_width [expr {$width - 2 * $margin}]
    set spacing_a [expr {$n_a > 1 ? double($avail_width) / ($n_a - 1) : 0}]
    set spacing_b [expr {$n_b > 1 ? double($avail_width) / ($n_b - 1) : 0}]

    set max_degree 1
    foreach node $network_nodes_a {
        set deg [lindex $node 5]
        if {$deg > $max_degree} { set max_degree $deg }
    }
    foreach node $network_nodes_b {
        set deg [lindex $node 5]
        if {$deg > $max_degree} { set max_degree $deg }
    }

    array set pos_a {}
    array set pos_b {}

    # Draw Selection A nodes (top row)
    set x $margin
    foreach node $network_nodes_a {
        lassign $node key chain resid resname segname degree

        set radius [get_node_radius $degree $max_degree]
        set color [get_node_color $chain $segname]

        set pos_a($key) [list $x $row_a_y]

        $network_canvas create oval \
            [expr {$x - $radius}] [expr {$row_a_y - $radius}] \
            [expr {$x + $radius}] [expr {$row_a_y + $radius}] \
            -fill $color -outline "#333333" -width 1 \
            -tags [list node node_a "node_$key"]

        $network_canvas create text $x [expr {$row_a_y - $radius - 5}] \
            -text "${resname}${resid}" -anchor s -font SmallFont -fill "#333333" -angle 45 \
            -tags [list label "label_$key"]

        set x [expr {$x + $spacing_a}]
    }

    # Draw Selection B nodes (bottom row)
    set x $margin
    foreach node $network_nodes_b {
        lassign $node key chain resid resname segname degree

        set radius [get_node_radius $degree $max_degree]
        set color [get_node_color $chain $segname]

        set pos_b($key) [list $x $row_b_y]

        $network_canvas create oval \
            [expr {$x - $radius}] [expr {$row_b_y - $radius}] \
            [expr {$x + $radius}] [expr {$row_b_y + $radius}] \
            -fill $color -outline "#333333" -width 1 \
            -tags [list node node_b "node_$key"]

        $network_canvas create text $x [expr {$row_b_y + $radius + 5}] \
            -text "${resname}${resid}" -anchor n -font SmallFont -fill "#333333" -angle 45 \
            -tags [list label "label_$key"]

        set x [expr {$x + $spacing_b}]
    }

    # Draw edges
    draw_network_edges pos_a pos_b $row_a_y $row_b_y

    # Row labels
    $network_canvas create text 20 $row_a_y \
        -text "Sel A" -font BodyFont -anchor e -fill "#666666"
    $network_canvas create text 20 $row_b_y \
        -text "Sel B" -font BodyFont -anchor e -fill "#666666"

    set total_width [expr {max($width, $margin + max($n_a, $n_b) * max($spacing_a, $spacing_b) + $margin)}]
    $network_canvas configure -scrollregion [list 0 0 $total_width $height]
}

################################################################################
# Circular Layout
################################################################################

proc ::Interactions::Tabs::draw_network_circular {} {
    variable network_canvas
    variable network_nodes_a
    variable network_nodes_b
    variable network_edges

    set width [winfo width $network_canvas]
    set height [winfo height $network_canvas]

    if {$width < 100 || $height < 100} return

    set cx [expr {$width / 2.0}]
    set cy [expr {$height / 2.0}]
    set radius [expr {min($width, $height) / 2.0 - 80}]

    set n_a [llength $network_nodes_a]
    set n_b [llength $network_nodes_b]

    if {$n_a == 0 || $n_b == 0} return

    set max_degree 1
    foreach node $network_nodes_a {
        set deg [lindex $node 5]
        if {$deg > $max_degree} { set max_degree $deg }
    }
    foreach node $network_nodes_b {
        set deg [lindex $node 5]
        if {$deg > $max_degree} { set max_degree $deg }
    }

    array set pos_a {}
    array set pos_b {}

    # Selection A on left semicircle (90 to 270 degrees)
    set angle_start [expr {3.14159 / 2}]  ;# 90 degrees
    set angle_range [expr {3.14159}]       ;# 180 degrees
    set angle_step [expr {$n_a > 1 ? $angle_range / ($n_a - 1) : 0}]

    set angle $angle_start
    foreach node $network_nodes_a {
        lassign $node key chain resid resname segname degree

        set x [expr {$cx + $radius * cos($angle)}]
        set y [expr {$cy + $radius * sin($angle)}]

        set node_radius [get_node_radius $degree $max_degree]
        set color [get_node_color $chain $segname]

        set pos_a($key) [list $x $y]

        $network_canvas create oval \
            [expr {$x - $node_radius}] [expr {$y - $node_radius}] \
            [expr {$x + $node_radius}] [expr {$y + $node_radius}] \
            -fill $color -outline "#333333" -width 1 \
            -tags [list node node_a "node_$key"]

        # Label on outside
        set label_x [expr {$cx + ($radius + 20) * cos($angle)}]
        set label_y [expr {$cy + ($radius + 20) * sin($angle)}]
        set anchor [expr {$x < $cx ? "e" : "w"}]

        $network_canvas create text $label_x $label_y \
            -text "${resname}${resid}" -anchor $anchor -font SmallFont -fill "#333333" \
            -tags [list label "label_$key"]

        set angle [expr {$angle + $angle_step}]
    }

    # Selection B on right semicircle (270 to 450/90 degrees)
    set angle_start [expr {-3.14159 / 2}]  ;# -90 degrees (270)
    set angle_step [expr {$n_b > 1 ? $angle_range / ($n_b - 1) : 0}]

    set angle $angle_start
    foreach node $network_nodes_b {
        lassign $node key chain resid resname segname degree

        set x [expr {$cx + $radius * cos($angle)}]
        set y [expr {$cy + $radius * sin($angle)}]

        set node_radius [get_node_radius $degree $max_degree]
        set color [get_node_color $chain $segname]

        set pos_b($key) [list $x $y]

        $network_canvas create oval \
            [expr {$x - $node_radius}] [expr {$y - $node_radius}] \
            [expr {$x + $node_radius}] [expr {$y + $node_radius}] \
            -fill $color -outline "#333333" -width 1 \
            -tags [list node node_b "node_$key"]

        set label_x [expr {$cx + ($radius + 20) * cos($angle)}]
        set label_y [expr {$cy + ($radius + 20) * sin($angle)}]
        set anchor [expr {$x > $cx ? "w" : "e"}]

        $network_canvas create text $label_x $label_y \
            -text "${resname}${resid}" -anchor $anchor -font SmallFont -fill "#333333" \
            -tags [list label "label_$key"]

        set angle [expr {$angle + $angle_step}]
    }

    # Draw edges
    draw_network_edges pos_a pos_b $cx $cy

    # Labels
    $network_canvas create text [expr {$cx - $radius - 40}] $cy \
        -text "Selection A" -font BodyFont -anchor e -fill "#666666"
    $network_canvas create text [expr {$cx + $radius + 40}] $cy \
        -text "Selection B" -font BodyFont -anchor w -fill "#666666"

    $network_canvas configure -scrollregion [list 0 0 $width $height]
}

################################################################################
# Orbit Layout
################################################################################

proc ::Interactions::Tabs::draw_network_orbit {} {
    variable network_canvas
    variable network_nodes_a
    variable network_nodes_b
    variable network_edges
    variable orbit_inner_radius
    variable orbit_outer_radius
    variable network_node_color

    set width [winfo width $network_canvas]
    set height [winfo height $network_canvas]

    if {$width < 100 || $height < 100} return

    set cx [expr {$width / 2.0}]
    set cy [expr {$height / 2.0}]
    set max_radius [expr {min($width, $height) / 2.0 - 60}]

    set n_a [llength $network_nodes_a]
    set n_b [llength $network_nodes_b]

    if {$n_a == 0 && $n_b == 0} return

    # Combine all nodes and track their original selection (A or B)
    # Node structure: [key chain resid resname segname degree]
    set all_nodes {}
    foreach node $network_nodes_a {
        lappend all_nodes [list $node "A"]
    }
    foreach node $network_nodes_b {
        lappend all_nodes [list $node "B"]
    }

    # Group nodes by segname (or chain if coloring by chain)
    # Count residues with interactions per group
    array set group_nodes {}
    array set group_counts {}

    foreach item $all_nodes {
        lassign $item node selection
        lassign $node key chain resid resname segname degree

        # Determine grouping key based on color mode
        if {$network_node_color eq "segname" && $segname ne ""} {
            set group_key $segname
        } else {
            set group_key $chain
        }

        if {![info exists group_counts($group_key)]} {
            set group_counts($group_key) 0
            set group_nodes($group_key) {}
        }

        incr group_counts($group_key)
        lappend group_nodes($group_key) $item
    }

    # Find the group with the smallest count
    set min_count -1
    set inner_group ""
    foreach group [array names group_counts] {
        if {$min_count < 0 || $group_counts($group) < $min_count} {
            set min_count $group_counts($group)
            set inner_group $group
        }
    }

    # Build inner and outer node lists
    set inner_nodes {}
    set outer_nodes {}

    foreach group [array names group_nodes] {
        foreach item $group_nodes($group) {
            if {$group eq $inner_group} {
                lappend inner_nodes $item
            } else {
                lappend outer_nodes $item
            }
        }
    }

    set n_inner [llength $inner_nodes]
    set n_outer [llength $outer_nodes]

    # Build label for inner circle
    if {$network_node_color eq "segname"} {
        set inner_label "Segment: $inner_group"
    } else {
        set inner_label "Chain: $inner_group"
    }

    # Build label for outer circle (list other groups)
    set outer_groups {}
    foreach group [array names group_counts] {
        if {$group ne $inner_group} {
            lappend outer_groups $group
        }
    }
    if {[llength $outer_groups] == 1} {
        if {$network_node_color eq "segname"} {
            set outer_label "Segment: [lindex $outer_groups 0]"
        } else {
            set outer_label "Chain: [lindex $outer_groups 0]"
        }
    } elseif {[llength $outer_groups] > 1} {
        set outer_label "Others: [join [lsort $outer_groups] ", "]"
    } else {
        set outer_label "Outer"
    }

    # Calculate actual radii from fractions
    set inner_r [expr {$orbit_inner_radius * $max_radius}]
    set outer_r [expr {$orbit_outer_radius * $max_radius}]

    # Calculate max degree for node sizing (degree is at index 5)
    set max_degree 1
    foreach item $all_nodes {
        lassign $item node selection
        set deg [lindex $node 5]
        if {$deg > $max_degree} { set max_degree $deg }
    }

    array set pos_a {}
    array set pos_b {}

    # Draw inner circle nodes
    set angle_step_inner [expr {$n_inner > 0 ? 2.0 * 3.14159265359 / $n_inner : 0}]
    set angle [expr {-3.14159265359 / 2.0}]  ;# Start from top

    foreach item $inner_nodes {
        lassign $item node selection
        lassign $node key chain resid resname segname degree

        set x [expr {$cx + $inner_r * cos($angle)}]
        set y [expr {$cy + $inner_r * sin($angle)}]

        set node_radius [get_node_radius $degree $max_degree]
        set color [get_node_color $chain $segname]

        if {$selection eq "A"} {
            set pos_a($key) [list $x $y]
            set node_tag "node_a"
        } else {
            set pos_b($key) [list $x $y]
            set node_tag "node_b"
        }

        $network_canvas create oval \
            [expr {$x - $node_radius}] [expr {$y - $node_radius}] \
            [expr {$x + $node_radius}] [expr {$y + $node_radius}] \
            -fill $color -outline "#333333" -width 1 \
            -tags [list node $node_tag "node_$key"]

        # Label positioned toward center or outside based on angle
        set label_r [expr {$inner_r - 25}]
        if {$label_r < 20} { set label_r [expr {$inner_r + 20}] }
        set label_x [expr {$cx + $label_r * cos($angle)}]
        set label_y [expr {$cy + $label_r * sin($angle)}]

        # Determine anchor based on position
        set anchor "center"
        if {abs($x - $cx) > 10} {
            set anchor [expr {$x < $cx ? "e" : "w"}]
        }

        $network_canvas create text $label_x $label_y \
            -text "${resname}${resid}" -anchor $anchor -font SmallFont -fill "#333333" \
            -tags [list label "label_$key"]

        set angle [expr {$angle + $angle_step_inner}]
    }

    # Draw outer circle nodes
    set angle_step_outer [expr {$n_outer > 0 ? 2.0 * 3.14159265359 / $n_outer : 0}]
    set angle [expr {-3.14159265359 / 2.0}]  ;# Start from top

    foreach item $outer_nodes {
        lassign $item node selection
        lassign $node key chain resid resname segname degree

        set x [expr {$cx + $outer_r * cos($angle)}]
        set y [expr {$cy + $outer_r * sin($angle)}]

        set node_radius [get_node_radius $degree $max_degree]
        set color [get_node_color $chain $segname]

        if {$selection eq "A"} {
            set pos_a($key) [list $x $y]
            set node_tag "node_a"
        } else {
            set pos_b($key) [list $x $y]
            set node_tag "node_b"
        }

        $network_canvas create oval \
            [expr {$x - $node_radius}] [expr {$y - $node_radius}] \
            [expr {$x + $node_radius}] [expr {$y + $node_radius}] \
            -fill $color -outline "#333333" -width 1 \
            -tags [list node $node_tag "node_$key"]

        # Label on outside
        set label_r [expr {$outer_r + 20}]
        set label_x [expr {$cx + $label_r * cos($angle)}]
        set label_y [expr {$cy + $label_r * sin($angle)}]

        # Determine anchor based on position
        set anchor "center"
        if {abs($x - $cx) > 10} {
            set anchor [expr {$x < $cx ? "e" : "w"}]
        }

        $network_canvas create text $label_x $label_y \
            -text "${resname}${resid}" -anchor $anchor -font SmallFont -fill "#333333" \
            -tags [list label "label_$key"]

        set angle [expr {$angle + $angle_step_outer}]
    }

    # Draw edges
    draw_network_edges pos_a pos_b $cx $cy

    # Draw circle guides (subtle)
    $network_canvas create oval \
        [expr {$cx - $inner_r}] [expr {$cy - $inner_r}] \
        [expr {$cx + $inner_r}] [expr {$cy + $inner_r}] \
        -outline "#e0e0e0" -width 1 -dash {2 4} -tags guide
    $network_canvas create oval \
        [expr {$cx - $outer_r}] [expr {$cy - $outer_r}] \
        [expr {$cx + $outer_r}] [expr {$cy + $outer_r}] \
        -outline "#e0e0e0" -width 1 -dash {2 4} -tags guide

    # Lower guides below everything
    $network_canvas lower guide

    # Labels for inner/outer
    $network_canvas create text $cx [expr {$cy - $inner_r - 15}] \
        -text "$inner_label ($n_inner)" -font SmallFont -anchor s -fill "#888888"
    $network_canvas create text $cx [expr {$cy - $outer_r - 15}] \
        -text "$outer_label ($n_outer)" -font SmallFont -anchor s -fill "#666666"

    $network_canvas configure -scrollregion [list 0 0 $width $height]
}

################################################################################
# Tripartite Layout
################################################################################

proc ::Interactions::Tabs::draw_network_tripartite {} {
    variable network_canvas
    variable network_nodes_a
    variable network_nodes_b
    variable network_edges

    set width [winfo width $network_canvas]
    set height [winfo height $network_canvas]

    if {$width < 100 || $height < 100} return

    set n_a [llength $network_nodes_a]
    set n_b [llength $network_nodes_b]

    if {$n_a == 0 || $n_b == 0} return

    set margin 80

    # Determine which selection goes in the center (fewer elements)
    if {$n_a <= $n_b} {
        set center_nodes $network_nodes_a
        set side_nodes $network_nodes_b
        set center_is_a 1
        set center_label "Selection A"
        set side_label "Selection B"
    } else {
        set center_nodes $network_nodes_b
        set side_nodes $network_nodes_a
        set center_is_a 0
        set center_label "Selection B"
        set side_label "Selection A"
    }

    set n_center [llength $center_nodes]
    set n_side [llength $side_nodes]

    # Column positions: left, center, right
    set col_left [expr {$margin + 40}]
    set col_center [expr {$width / 2.0}]
    set col_right [expr {$width - $margin - 40}]

    # Calculate max degree for node sizing
    set max_degree 1
    foreach node $network_nodes_a {
        set deg [lindex $node 5]
        if {$deg > $max_degree} { set max_degree $deg }
    }
    foreach node $network_nodes_b {
        set deg [lindex $node 5]
        if {$deg > $max_degree} { set max_degree $deg }
    }

    # Build connectivity map: for each side node, find which center nodes it connects to
    # and calculate average Y position of connected center nodes
    array set side_node_connections {}

    # First, we need to assign Y positions to center nodes
    set avail_height [expr {$height - 2 * $margin}]
    set spacing_center [expr {$n_center > 1 ? double($avail_height) / ($n_center - 1) : 0}]

    # Create center node position map (key -> y position)
    array set center_y_pos {}
    set y $margin
    foreach node $center_nodes {
        set key [lindex $node 0]
        set center_y_pos($key) $y
        set y [expr {$y + $spacing_center}]
    }

    # For each side node, calculate average Y of its connected center nodes
    foreach node $side_nodes {
        set side_key [lindex $node 0]
        set connected_ys {}

        foreach edge $network_edges {
            set key_a "[dict get $edge chainA]:[dict get $edge residA]"
            set key_b "[dict get $edge chainB]:[dict get $edge residB]"

            if {$center_is_a} {
                set center_key $key_a
                set edge_side_key $key_b
            } else {
                set center_key $key_b
                set edge_side_key $key_a
            }

            if {$edge_side_key eq $side_key && [info exists center_y_pos($center_key)]} {
                lappend connected_ys $center_y_pos($center_key)
            }
        }

        # Calculate average Y position
        if {[llength $connected_ys] > 0} {
            set sum 0.0
            foreach cy $connected_ys {
                set sum [expr {$sum + $cy}]
            }
            set avg_y [expr {$sum / [llength $connected_ys]}]
        } else {
            # No connections, place in middle
            set avg_y [expr {$height / 2.0}]
        }

        set side_node_connections($side_key) $avg_y
    }

    # Partition side nodes into left and right based on their average connection Y
    # Nodes connecting to top half go left, bottom half go right
    # This helps minimize crossings
    set center_y [expr {$height / 2.0}]

    set left_nodes {}
    set right_nodes {}

    foreach node $side_nodes {
        set key [lindex $node 0]
        set avg_y $side_node_connections($key)

        if {$avg_y <= $center_y} {
            lappend left_nodes $node
        } else {
            lappend right_nodes $node
        }
    }

    # Balance: if one side is empty, split evenly
    if {[llength $left_nodes] == 0 && [llength $right_nodes] > 0} {
        set half [expr {[llength $right_nodes] / 2}]
        set left_nodes [lrange $right_nodes 0 [expr {$half - 1}]]
        set right_nodes [lrange $right_nodes $half end]
    } elseif {[llength $right_nodes] == 0 && [llength $left_nodes] > 0} {
        set half [expr {[llength $left_nodes] / 2}]
        set right_nodes [lrange $left_nodes $half end]
        set left_nodes [lrange $left_nodes 0 [expr {$half - 1}]]
    }

    # Sort left and right nodes by their average connection Y for optimal placement
    set left_nodes [lsort -command [list ::Interactions::Tabs::compare_by_avg_y side_node_connections] $left_nodes]
    set right_nodes [lsort -command [list ::Interactions::Tabs::compare_by_avg_y side_node_connections] $right_nodes]

    set n_left [llength $left_nodes]
    set n_right [llength $right_nodes]

    # Calculate spacing for left and right columns
    set spacing_left [expr {$n_left > 1 ? double($avail_height) / ($n_left - 1) : 0}]
    set spacing_right [expr {$n_right > 1 ? double($avail_height) / ($n_right - 1) : 0}]

    # Position arrays
    array set pos_a {}
    array set pos_b {}

    # Draw center nodes
    set y $margin
    foreach node $center_nodes {
        lassign $node key chain resid resname segname degree

        set radius [get_node_radius $degree $max_degree]
        set color [get_node_color $chain $segname]

        if {$center_is_a} {
            set pos_a($key) [list $col_center $y]
        } else {
            set pos_b($key) [list $col_center $y]
        }

        $network_canvas create oval \
            [expr {$col_center - $radius}] [expr {$y - $radius}] \
            [expr {$col_center + $radius}] [expr {$y + $radius}] \
            -fill $color -outline "#333333" -width 1 \
            -tags [list node [expr {$center_is_a ? "node_a" : "node_b"}] "node_$key"]

        # Label below node
        $network_canvas create text $col_center [expr {$y + $radius + 3}] \
            -text "${resname}${resid}" -anchor n -font SmallFont -fill "#333333" \
            -tags [list label "label_$key"]

        set y [expr {$y + $spacing_center}]
    }

    # Draw left column nodes
    set y $margin
    if {$n_left == 1} {
        set y [expr {$height / 2.0}]
    }
    foreach node $left_nodes {
        lassign $node key chain resid resname segname degree

        set radius [get_node_radius $degree $max_degree]
        set color [get_node_color $chain $segname]

        if {$center_is_a} {
            set pos_b($key) [list $col_left $y]
        } else {
            set pos_a($key) [list $col_left $y]
        }

        $network_canvas create oval \
            [expr {$col_left - $radius}] [expr {$y - $radius}] \
            [expr {$col_left + $radius}] [expr {$y + $radius}] \
            -fill $color -outline "#333333" -width 1 \
            -tags [list node [expr {$center_is_a ? "node_b" : "node_a"}] "node_$key"]

        # Label to the left
        $network_canvas create text [expr {$col_left - $radius - 5}] $y \
            -text "${resname}${resid}" -anchor e -font SmallFont -fill "#333333" \
            -tags [list label "label_$key"]

        set y [expr {$y + $spacing_left}]
    }

    # Draw right column nodes
    set y $margin
    if {$n_right == 1} {
        set y [expr {$height / 2.0}]
    }
    foreach node $right_nodes {
        lassign $node key chain resid resname segname degree

        set radius [get_node_radius $degree $max_degree]
        set color [get_node_color $chain $segname]

        if {$center_is_a} {
            set pos_b($key) [list $col_right $y]
        } else {
            set pos_a($key) [list $col_right $y]
        }

        $network_canvas create oval \
            [expr {$col_right - $radius}] [expr {$y - $radius}] \
            [expr {$col_right + $radius}] [expr {$y + $radius}] \
            -fill $color -outline "#333333" -width 1 \
            -tags [list node [expr {$center_is_a ? "node_b" : "node_a"}] "node_$key"]

        # Label to the right
        $network_canvas create text [expr {$col_right + $radius + 5}] $y \
            -text "${resname}${resid}" -anchor w -font SmallFont -fill "#333333" \
            -tags [list label "label_$key"]

        set y [expr {$y + $spacing_right}]
    }

    # Draw edges
    draw_network_edges pos_a pos_b $col_center $col_center

    # Column headers
    $network_canvas create text $col_left [expr {$margin - 30}] \
        -text "$side_label (L)" -font BodyFont -anchor s -fill "#666666"
    $network_canvas create text $col_center [expr {$margin - 30}] \
        -text "$center_label" -font BodyFont -anchor s -fill "#666666"
    $network_canvas create text $col_right [expr {$margin - 30}] \
        -text "$side_label (R)" -font BodyFont -anchor s -fill "#666666"

    # Configure scroll region
    set max_n [expr {max($n_center, $n_left, $n_right)}]
    set total_height [expr {max($height, $margin * 2 + $max_n * 30)}]
    $network_canvas configure -scrollregion [list 0 0 $width $total_height]
}

# Helper proc for sorting nodes by their average connection Y position
proc ::Interactions::Tabs::compare_by_avg_y {conn_array_name node1 node2} {
    upvar $conn_array_name conn_array

    set key1 [lindex $node1 0]
    set key2 [lindex $node2 0]

    set y1 0
    set y2 0

    if {[info exists conn_array($key1)]} {
        set y1 $conn_array($key1)
    }
    if {[info exists conn_array($key2)]} {
        set y2 $conn_array($key2)
    }

    if {$y1 < $y2} {
        return -1
    } elseif {$y1 > $y2} {
        return 1
    }
    return 0
}

################################################################################
# Edge Drawing
################################################################################

proc ::Interactions::Tabs::draw_network_edges {pos_a_name pos_b_name arg1 arg2} {
    variable network_canvas
    variable network_edges
    variable network_edge_style
    variable network_edge_color

    upvar $pos_a_name pos_a
    upvar $pos_b_name pos_b

    # Get persistence range for normalization
    set pers_min [::Interactions::Config::get persistenceMin]
    set pers_max [::Interactions::Config::get persistenceMax]
    set range [expr {$pers_max - $pers_min}]
    if {$range <= 0} { set range 100.0 }

    foreach edge $network_edges {
        set key_a "[dict get $edge chainA]:[dict get $edge residA]"
        set key_b "[dict get $edge chainB]:[dict get $edge residB]"

        if {![info exists pos_a($key_a)] || ![info exists pos_b($key_b)]} continue

        lassign $pos_a($key_a) x1 y1
        lassign $pos_b($key_b) x2 y2

        # Get edge properties
        set type [dict get $edge type]

        set persistence 50.0
        if {[dict exists $edge persistence]} {
            set persistence [dict get $edge persistence]
        }

        # Normalize persistence for line width and colormap
        set normalized [expr {($persistence - $pers_min) / $range}]
        set normalized [expr {max(0.0, min(1.0, $normalized))}]

        # Get color based on edge color mode
        if {$network_edge_color eq "type"} {
            set color [::Interactions::Theme::get_interaction_color $type]
        } else {
            set color [get_edge_colormap_color $normalized $network_edge_color]
        }

        # Line width based on persistence (1-4 pixels)
        set line_width [expr {1 + 3 * $normalized}]

        if {$network_edge_style eq "curved"} {
            # Bezier curve
            set mx [expr {($x1 + $x2) / 2.0}]
            set my [expr {($y1 + $y2) / 2.0}]

            # Control point offset
            set dx [expr {$x2 - $x1}]
            set dy [expr {$y2 - $y1}]
            set offset [expr {min(abs($dx), abs($dy)) * 0.3}]

            # Perpendicular offset for curve
            set cx [expr {$mx - $dy * 0.2}]
            set cy [expr {$my + $dx * 0.2}]

            $network_canvas create line $x1 $y1 $cx $cy $x2 $y2 \
                -fill $color -width $line_width -smooth true \
                -tags [list edge "edge_${key_a}_${key_b}"]
        } else {
            $network_canvas create line $x1 $y1 $x2 $y2 \
                -fill $color -width $line_width \
                -tags [list edge "edge_${key_a}_${key_b}"]
        }
    }

    # Raise nodes above edges
    $network_canvas raise node
    $network_canvas raise label
}

################################################################################
# Helper Functions
################################################################################

proc ::Interactions::Tabs::get_node_radius {degree max_degree} {
    variable network_node_size

    if {$network_node_size eq "fixed"} {
        return 8
    }

    # Scale by sqrt of degree for area-proportional sizing
    set min_radius 5
    set max_radius 20

    set scale [expr {sqrt(double($degree) / $max_degree)}]
    return [expr {$min_radius + ($max_radius - $min_radius) * $scale}]
}

proc ::Interactions::Tabs::get_chain_color {chain} {
    # Color palette for different chains (using dict for reliable lookup)
    set colors [dict create A "#4E79A7" B "#F28E2B" C "#E15759" D "#76B7B2" E "#59A14F" F "#EDC948" G "#B07AA1" H "#FF9DA7" I "#9C755F" J "#BAB0AC"]

    if {[dict exists $colors $chain]} {
        return [dict get $colors $chain]
    }

    # Default color for unknown chains
    return "#888888"
}

proc ::Interactions::Tabs::get_segname_color {segname} {
    # Color palette for different segment names
    # Uses a different but complementary palette to chain colors
    variable segname_color_map

    # Initialize color map if not exists
    if {![info exists segname_color_map]} {
        array set segname_color_map {}
    }

    # Check if we already assigned a color to this segname
    if {[info exists segname_color_map($segname)]} {
        return $segname_color_map($segname)
    }

    # Color palette for segnames (distinct from chain colors)
    set palette {
        "#1F77B4" "#FF7F0E" "#2CA02C" "#D62728" "#9467BD"
        "#8C564B" "#E377C2" "#7F7F7F" "#BCBD22" "#17BECF"
        "#AEC7E8" "#FFBB78" "#98DF8A" "#FF9896" "#C5B0D5"
        "#C49C94" "#F7B6D2" "#C7C7C7" "#DBDB8D" "#9EDAE5"
    }

    # Assign next available color based on how many we've used
    set num_assigned [array size segname_color_map]
    set color_idx [expr {$num_assigned % [llength $palette]}]
    set color [lindex $palette $color_idx]

    set segname_color_map($segname) $color
    return $color
}

proc ::Interactions::Tabs::get_node_color {chain segname} {
    # Get node color based on current color mode setting
    variable network_node_color

    if {$network_node_color eq "segname" && $segname ne ""} {
        return [get_segname_color $segname]
    }

    # Default to chain coloring
    return [get_chain_color $chain]
}

################################################################################
# Edge Colormap Functions
################################################################################

proc ::Interactions::Tabs::get_edge_colormap_color {normalized colormap} {
    # normalized is 0.0 to 1.0 (based on persistence)
    set n [expr {max(0.0, min(1.0, $normalized))}]

    switch $colormap {
        "viridis" { return [edge_viridis_color $n] }
        "hot"     { return [edge_hot_color $n] }
        "rainbow" { return [edge_rainbow_color $n] }
        "blues"   { return [edge_blues_color $n] }
        "grayscale" { return [edge_grayscale_color $n] }
        default   { return [edge_viridis_color $n] }
    }
}

proc ::Interactions::Tabs::edge_viridis_color {n} {
    # Viridis colormap approximation
    if {$n < 0.25} {
        set t [expr {$n / 0.25}]
        set r [expr {int(68 + $t * (33 - 68))}]
        set g [expr {int(1 + $t * (145 - 1))}]
        set b [expr {int(84 + $t * (140 - 84))}]
    } elseif {$n < 0.5} {
        set t [expr {($n - 0.25) / 0.25}]
        set r [expr {int(33 + $t * (53 - 33))}]
        set g [expr {int(145 + $t * (183 - 145))}]
        set b [expr {int(140 + $t * (121 - 140))}]
    } elseif {$n < 0.75} {
        set t [expr {($n - 0.5) / 0.25}]
        set r [expr {int(53 + $t * (143 - 53))}]
        set g [expr {int(183 + $t * (215 - 183))}]
        set b [expr {int(121 + $t * (68 - 121))}]
    } else {
        set t [expr {($n - 0.75) / 0.25}]
        set r [expr {int(143 + $t * (253 - 143))}]
        set g [expr {int(215 + $t * (231 - 215))}]
        set b [expr {int(68 + $t * (37 - 68))}]
    }
    return [format "#%02x%02x%02x" $r $g $b]
}

proc ::Interactions::Tabs::edge_hot_color {n} {
    # Hot colormap: black -> red -> yellow -> white
    if {$n < 0.33} {
        set t [expr {$n / 0.33}]
        set r [expr {int(255 * $t)}]
        set g 0
        set b 0
    } elseif {$n < 0.67} {
        set t [expr {($n - 0.33) / 0.34}]
        set r 255
        set g [expr {int(255 * $t)}]
        set b 0
    } else {
        set t [expr {($n - 0.67) / 0.33}]
        set r 255
        set g 255
        set b [expr {int(255 * $t)}]
    }
    return [format "#%02x%02x%02x" $r $g $b]
}

proc ::Interactions::Tabs::edge_rainbow_color {n} {
    # Rainbow: blue -> cyan -> green -> yellow -> red
    if {$n < 0.25} {
        set t [expr {$n / 0.25}]
        set r 0
        set g [expr {int(255 * $t)}]
        set b 255
    } elseif {$n < 0.5} {
        set t [expr {($n - 0.25) / 0.25}]
        set r 0
        set g 255
        set b [expr {int(255 * (1 - $t))}]
    } elseif {$n < 0.75} {
        set t [expr {($n - 0.5) / 0.25}]
        set r [expr {int(255 * $t)}]
        set g 255
        set b 0
    } else {
        set t [expr {($n - 0.75) / 0.25}]
        set r 255
        set g [expr {int(255 * (1 - $t))}]
        set b 0
    }
    return [format "#%02x%02x%02x" $r $g $b]
}

proc ::Interactions::Tabs::edge_blues_color {n} {
    # Blues: light blue -> dark blue
    set r [expr {int(247 - $n * 200)}]
    set g [expr {int(251 - $n * 180)}]
    set b [expr {int(255 - $n * 50)}]
    return [format "#%02x%02x%02x" $r $g $b]
}

proc ::Interactions::Tabs::edge_grayscale_color {n} {
    # Grayscale: white -> black
    set v [expr {int(255 * (1 - $n))}]
    return [format "#%02x%02x%02x" $v $v $v]
}

################################################################################
# Event Handlers
################################################################################

proc ::Interactions::Tabs::on_network_resize {width height} {
    after cancel [namespace code draw_network]
    after 150 [namespace code draw_network]
}

proc ::Interactions::Tabs::on_layout_changed {} {
    variable network_layout
    variable orbit_controls_frame

    # Show/hide orbit controls based on layout selection
    if {$network_layout eq "orbit"} {
        grid $orbit_controls_frame -row 1 -column 0 -sticky ew -padx 5 -pady {2 2}
    } else {
        grid forget $orbit_controls_frame
    }

    # Redraw the network
    draw_network
}

proc ::Interactions::Tabs::on_orbit_radius_changed {args} {
    variable network_layout
    variable orbit_inner_radius
    variable orbit_outer_radius

    # Ensure inner radius is less than outer radius
    if {$orbit_inner_radius >= $orbit_outer_radius} {
        set orbit_inner_radius [expr {$orbit_outer_radius - 0.1}]
        if {$orbit_inner_radius < 0.1} {
            set orbit_inner_radius 0.1
            set orbit_outer_radius 0.2
        }
    }

    # Only redraw if we're in orbit layout
    if {$network_layout eq "orbit"} {
        after cancel [namespace code draw_network]
        after 100 [namespace code draw_network]
    }
}

proc ::Interactions::Tabs::on_network_motion {x y} {
    variable network_canvas

    set item [$network_canvas find withtag current]
    if {$item eq ""} {
        hide_network_tooltip
        # Reset edge colors to their original values
        restore_edge_colors
        return
    }

    set tags [$network_canvas gettags $item]

    # Check if hovering over a node
    if {"node" in $tags} {
        foreach tag $tags {
            # Match node_CHAIN:RESID pattern (contains colon), not node_a or node_b
            if {[string match "node_*:*" $tag]} {
                set key [string range $tag 5 end]
                show_network_node_tooltip $x $y $key
                highlight_node_edges $key
                return
            }
        }
    }

    # Not hovering over a node, restore colors
    hide_network_tooltip
    restore_edge_colors
}

proc ::Interactions::Tabs::highlight_node_edges {key} {
    variable network_canvas
    variable network_edges
    variable network_edge_color
    variable network_nodes_a
    variable network_nodes_b

    # Dim all edges first
    $network_canvas itemconfigure edge -fill "#dddddd"

    # Dim all nodes (gray fill with gray outline)
    $network_canvas itemconfigure node -fill "#cccccc" -outline "#999999"

    # Dim all labels
    $network_canvas itemconfigure label -fill "#999999"

    # Get persistence range for colormap normalization
    set pers_min [::Interactions::Config::get persistenceMin]
    set pers_max [::Interactions::Config::get persistenceMax]
    set range [expr {$pers_max - $pers_min}]
    if {$range <= 0} { set range 100.0 }

    # Build set of connected node keys
    set connected_keys [list $key]

    # Highlight edges connected to this node and collect connected keys
    foreach edge $network_edges {
        set key_a "[dict get $edge chainA]:[dict get $edge residA]"
        set key_b "[dict get $edge chainB]:[dict get $edge residB]"

        if {$key_a eq $key || $key_b eq $key} {
            # Add the connected node to our list
            if {$key_a eq $key} {
                lappend connected_keys $key_b
            } else {
                lappend connected_keys $key_a
            }

            # Get color based on edge color mode
            if {$network_edge_color eq "type"} {
                set type [dict get $edge type]
                set color [::Interactions::Theme::get_interaction_color $type]
            } else {
                set persistence 50.0
                if {[dict exists $edge persistence]} {
                    set persistence [dict get $edge persistence]
                }
                set normalized [expr {($persistence - $pers_min) / $range}]
                set normalized [expr {max(0.0, min(1.0, $normalized))}]
                set color [get_edge_colormap_color $normalized $network_edge_color]
            }

            set edge_tag "edge_${key_a}_${key_b}"
            $network_canvas itemconfigure $edge_tag -fill $color
            # Raise highlighted edge above dimmed edges
            $network_canvas raise $edge_tag edge
        }
    }

    # Restore colors for connected nodes
    foreach ckey $connected_keys {
        # Find the node info to get chain/segname for proper coloring
        set found 0
        foreach node $network_nodes_a {
            if {[lindex $node 0] eq $ckey} {
                lassign $node k chain resid resname segname degree
                set color [get_node_color $chain $segname]
                $network_canvas itemconfigure "node_$ckey" -fill $color -outline "#333333"
                $network_canvas itemconfigure "label_$ckey" -fill "#333333"
                set found 1
                break
            }
        }
        if {!$found} {
            foreach node $network_nodes_b {
                if {[lindex $node 0] eq $ckey} {
                    lassign $node k chain resid resname segname degree
                    set color [get_node_color $chain $segname]
                    $network_canvas itemconfigure "node_$ckey" -fill $color -outline "#333333"
                    $network_canvas itemconfigure "label_$ckey" -fill "#333333"
                    break
                }
            }
        }
    }

    # Ensure nodes and labels stay on top
    $network_canvas raise node
    $network_canvas raise label
}

proc ::Interactions::Tabs::restore_edge_colors {} {
    variable network_canvas
    variable network_edges
    variable network_edge_color
    variable network_nodes_a
    variable network_nodes_b

    # Get persistence range for colormap normalization
    set pers_min [::Interactions::Config::get persistenceMin]
    set pers_max [::Interactions::Config::get persistenceMax]
    set range [expr {$pers_max - $pers_min}]
    if {$range <= 0} { set range 100.0 }

    # Restore original colors for all edges
    foreach edge $network_edges {
        set key_a "[dict get $edge chainA]:[dict get $edge residA]"
        set key_b "[dict get $edge chainB]:[dict get $edge residB]"

        # Get color based on edge color mode
        if {$network_edge_color eq "type"} {
            set type [dict get $edge type]
            set color [::Interactions::Theme::get_interaction_color $type]
        } else {
            set persistence 50.0
            if {[dict exists $edge persistence]} {
                set persistence [dict get $edge persistence]
            }
            set normalized [expr {($persistence - $pers_min) / $range}]
            set normalized [expr {max(0.0, min(1.0, $normalized))}]
            set color [get_edge_colormap_color $normalized $network_edge_color]
        }

        $network_canvas itemconfigure "edge_${key_a}_${key_b}" -fill $color
    }

    # Restore original colors for all nodes
    foreach node $network_nodes_a {
        lassign $node key chain resid resname segname degree
        set color [get_node_color $chain $segname]
        $network_canvas itemconfigure "node_$key" -fill $color -outline "#333333"
        $network_canvas itemconfigure "label_$key" -fill "#333333"
    }

    foreach node $network_nodes_b {
        lassign $node key chain resid resname segname degree
        set color [get_node_color $chain $segname]
        $network_canvas itemconfigure "node_$key" -fill $color -outline "#333333"
        $network_canvas itemconfigure "label_$key" -fill "#333333"
    }
}

proc ::Interactions::Tabs::show_network_node_tooltip {x y key} {
    variable network_canvas
    variable network_nodes_a
    variable network_nodes_b
    variable network_node_color

    # Find node info
    set info ""
    foreach node $network_nodes_a {
        if {[lindex $node 0] eq $key} {
            lassign $node k chain resid resname segname degree
            set info "Selection A\n${resname}${resid} (Chain $chain)"
            if {$segname ne "" && $network_node_color eq "segname"} {
                append info "\nSegment: $segname"
            }
            append info "\nConnections: $degree"
            break
        }
    }

    if {$info eq ""} {
        foreach node $network_nodes_b {
            if {[lindex $node 0] eq $key} {
                lassign $node k chain resid resname segname degree
                set info "Selection B\n${resname}${resid} (Chain $chain)"
                if {$segname ne "" && $network_node_color eq "segname"} {
                    append info "\nSegment: $segname"
                }
                append info "\nConnections: $degree"
                break
            }
        }
    }

    if {$info eq ""} return

    set canvas_x [expr {[winfo rootx $network_canvas] + $x + 15}]
    set canvas_y [expr {[winfo rooty $network_canvas] + $y + 15}]

    set tip .network_tooltip
    if {![winfo exists $tip]} {
        toplevel $tip -bd 1 -bg black
        wm overrideredirect $tip 1
        label $tip.label -bg "#ffffcc" -fg black -font SmallFont -justify left -padx 5 -pady 3
        pack $tip.label
    }

    $tip.label configure -text $info
    wm geometry $tip +${canvas_x}+${canvas_y}
    wm deiconify $tip
    raise $tip
}

proc ::Interactions::Tabs::hide_network_tooltip {} {
    variable network_canvas

    set tip .network_tooltip
    if {[winfo exists $tip]} {
        wm withdraw $tip
    }

    # Reset edge colors
    if {$network_canvas ne "" && [winfo exists $network_canvas]} {
        foreach item [$network_canvas find withtag edge] {
            set tags [$network_canvas gettags $item]
            foreach tag $tags {
                if {[string match "edge_*" $tag]} {
                    # Restore original color based on edge type
                    # For simplicity, we'll redraw on mouse leave
                }
            }
        }
    }
}

proc ::Interactions::Tabs::on_network_pan_start {x y} {
    variable network_pan_x
    variable network_pan_y
    set network_pan_x $x
    set network_pan_y $y
}

proc ::Interactions::Tabs::on_network_pan_move {x y} {
    variable network_canvas
    variable network_pan_x
    variable network_pan_y

    set dx [expr {$network_pan_x - $x}]
    set dy [expr {$network_pan_y - $y}]

    $network_canvas xview scroll $dx units
    $network_canvas yview scroll $dy units

    set network_pan_x $x
    set network_pan_y $y
}

proc ::Interactions::Tabs::on_network_mousewheel {delta} {
    variable network_canvas

    if {$delta > 0} {
        $network_canvas yview scroll -3 units
    } else {
        $network_canvas yview scroll 3 units
    }
}

################################################################################
# Placeholder
################################################################################

proc ::Interactions::Tabs::show_network_placeholder {} {
    variable network_canvas

    if {$network_canvas eq "" || ![winfo exists $network_canvas]} {
        return
    }

    $network_canvas delete all
    set width [winfo width $network_canvas]
    set height [winfo height $network_canvas]

    $network_canvas create text [expr {$width / 2}] [expr {$height / 2}] \
        -text "No interaction data.\nRun analysis to see network." \
        -font BodyFont -fill gray -justify center -tags placeholder
}

proc ::Interactions::Tabs::hide_network_placeholder {} {
    variable network_canvas

    if {$network_canvas ne "" && [winfo exists $network_canvas]} {
        $network_canvas delete placeholder
    }
}

puts "Interactions::Tabs::Network module loaded"
