################################################################################
# Chord Diagram Tab Module
# Displays interactions as a chord diagram with arcs connecting residues
################################################################################

namespace eval ::Interactions::Tabs {
    variable chord_canvas ""
    variable chord_frame ""

    # Chord display data
    variable chord_nodes {}
    variable chord_edges {}

    # Settings
    variable chord_sort "chain"  ;# chain, degree, name
    variable chord_show_labels 1
    variable chord_node_color "chain" ;# chain, segname
}

################################################################################
# Tab Creation
################################################################################

proc ::Interactions::Tabs::create_chord_tab {notebook} {
    variable chord_canvas
    variable chord_frame

    set tab [ttk::frame $notebook.chord -padding 0]
    $notebook add $tab -text "Chord"

    grid rowconfigure $tab 0 -weight 0
    grid rowconfigure $tab 1 -weight 1
    grid columnconfigure $tab 0 -weight 1

    # Controls frame
    set controls [ttk::frame $tab.controls]
    grid $controls -row 0 -column 0 -sticky ew -padx 5 -pady {5 2}

    # Sort selector
    ttk::label $controls.sort_lbl -text "Sort by:" -font BodyFont
    pack $controls.sort_lbl -side left -padx {0 4}

    ttk::combobox $controls.sort -textvariable ::Interactions::Tabs::chord_sort \
        -values {chain degree name} -state readonly -width 8 -font BodyFont
    pack $controls.sort -side left -padx {0 12}
    bind $controls.sort <<ComboboxSelected>> {::Interactions::Tabs::draw_chord}

    # Show labels toggle
    ttk::checkbutton $controls.labels -text "Show labels" \
        -variable ::Interactions::Tabs::chord_show_labels \
        -command {::Interactions::Tabs::draw_chord}
    pack $controls.labels -side left -padx {0 12}

    # Node color selector
    ttk::label $controls.color_lbl -text "Color by:" -font BodyFont
    pack $controls.color_lbl -side left -padx {0 4}

    ttk::combobox $controls.color -textvariable ::Interactions::Tabs::chord_node_color \
        -values {chain segname} -state readonly -width 8 -font BodyFont
    pack $controls.color -side left -padx {0 12}
    bind $controls.color <<ComboboxSelected>> {::Interactions::Tabs::draw_chord}

    # Type filters
    ttk::separator $controls.sep1 -orient vertical
    pack $controls.sep1 -side left -fill y -padx 12 -pady 2

    ttk::label $controls.show_lbl -text "Show:" -font BodyFont
    pack $controls.show_lbl -side left -padx {0 4}

    ttk::checkbutton $controls.hb -text "H-bonds" \
        -variable ::Interactions::Config::settings(showHbonds) \
        -command {::Interactions::Tabs::draw_chord}
    pack $controls.hb -side left -padx 4

    ttk::checkbutton $controls.salt -text "Salt" \
        -variable ::Interactions::Config::settings(showSalt) \
        -command {::Interactions::Tabs::draw_chord}
    pack $controls.salt -side left -padx 4

    ttk::checkbutton $controls.cont -text "Contacts" \
        -variable ::Interactions::Config::settings(showContacts) \
        -command {::Interactions::Tabs::draw_chord}
    pack $controls.cont -side left -padx 4

    # Legend
    ttk::separator $controls.sep2 -orient vertical
    pack $controls.sep2 -side left -fill y -padx 12 -pady 2

    # H-bond color indicator
    canvas $controls.hb_color -width 12 -height 12 -highlightthickness 0
    $controls.hb_color create rectangle 0 0 12 12 \
        -fill [::Interactions::Theme::get_interaction_color hbond] -outline ""
    pack $controls.hb_color -side left -padx {0 2}
    ttk::label $controls.hb_lbl -text "H-bond" -font SmallFont
    pack $controls.hb_lbl -side left -padx {0 8}

    canvas $controls.salt_color -width 12 -height 12 -highlightthickness 0
    $controls.salt_color create rectangle 0 0 12 12 \
        -fill [::Interactions::Theme::get_interaction_color salt] -outline ""
    pack $controls.salt_color -side left -padx {0 2}
    ttk::label $controls.salt_lbl -text "Salt" -font SmallFont
    pack $controls.salt_lbl -side left -padx {0 8}

    canvas $controls.cont_color -width 12 -height 12 -highlightthickness 0
    $controls.cont_color create rectangle 0 0 12 12 \
        -fill [::Interactions::Theme::get_interaction_color contact] -outline ""
    pack $controls.cont_color -side left -padx {0 2}
    ttk::label $controls.cont_lbl -text "Contact" -font SmallFont
    pack $controls.cont_lbl -side left

    # Canvas frame
    set chord_frame [ttk::frame $tab.frame]
    grid $chord_frame -row 1 -column 0 -sticky nsew -padx 5 -pady 5

    grid rowconfigure $chord_frame 0 -weight 1
    grid columnconfigure $chord_frame 0 -weight 1

    # Chord canvas (no scrollbars - fixed circular view)
    set chord_canvas [canvas $chord_frame.canvas -bg white -highlightthickness 0]
    grid $chord_canvas -row 0 -column 0 -sticky nsew

    # Bindings
    bind $chord_canvas <Configure> [list ::Interactions::Tabs::on_chord_resize %w %h]
    bind $chord_canvas <Motion> [list ::Interactions::Tabs::on_chord_motion %x %y]
    bind $chord_canvas <Leave> [list ::Interactions::Tabs::hide_chord_tooltip]

    # Show placeholder
    show_chord_placeholder

    return $tab
}

################################################################################
# Chord Drawing
################################################################################

proc ::Interactions::Tabs::draw_chord {} {
    variable chord_canvas
    variable chord_nodes
    variable chord_edges
    variable chord_sort

    if {$chord_canvas eq "" || ![winfo exists $chord_canvas]} {
        return
    }

    # Get data
    set interactions [::Interactions::Data::retrieve interactions]

    if {[llength $interactions] == 0} {
        show_chord_placeholder
        return
    }

    # Filter interactions
    set filtered [get_filtered_chord_interactions $interactions]

    if {[llength $filtered] == 0} {
        show_chord_placeholder
        return
    }

    hide_chord_placeholder
    $chord_canvas delete all

    # Build unique node list (all residues from both selections)
    array set node_map {}
    array set node_degree {}

    foreach int $filtered {
        set key_a "[dict get $int chainA]:[dict get $int residA]"
        set key_b "[dict get $int chainB]:[dict get $int residB]"

        if {![info exists node_map($key_a)]} {
            # Get segname if available
            set segA ""
            if {[dict exists $int segnameA]} {
                set segA [dict get $int segnameA]
            }
            set node_map($key_a) [list \
                [dict get $int chainA] \
                [dict get $int residA] \
                [dict get $int resnameA] \
                $segA \
                "A"]
            set node_degree($key_a) 0
        }

        if {![info exists node_map($key_b)]} {
            # Get segname if available
            set segB ""
            if {[dict exists $int segnameB]} {
                set segB [dict get $int segnameB]
            }
            set node_map($key_b) [list \
                [dict get $int chainB] \
                [dict get $int residB] \
                [dict get $int resnameB] \
                $segB \
                "B"]
            set node_degree($key_b) 0
        }

        incr node_degree($key_a)
        incr node_degree($key_b)
    }

    # Build node list with degrees
    # Node structure: [key chain resid resname segname selection degree]
    set chord_nodes {}
    foreach key [array names node_map] {
        set info $node_map($key)
        lappend chord_nodes [list $key {*}$info $node_degree($key)]
    }

    # Sort nodes (indices adjusted for new segname field)
    switch $chord_sort {
        "chain" {
            set chord_nodes [lsort -index 1 [lsort -index 2 -integer $chord_nodes]]
        }
        "degree" {
            set chord_nodes [lsort -index 6 -integer -decreasing $chord_nodes]
        }
        "name" {
            set chord_nodes [lsort -index 3 $chord_nodes]
        }
    }

    set chord_edges $filtered

    # Draw the chord diagram
    draw_chord_diagram
}

proc ::Interactions::Tabs::get_filtered_chord_interactions {interactions} {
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

proc ::Interactions::Tabs::draw_chord_diagram {} {
    variable chord_canvas
    variable chord_nodes
    variable chord_edges
    variable chord_show_labels
    variable chord_node_color

    set width [winfo width $chord_canvas]
    set height [winfo height $chord_canvas]

    if {$width < 100 || $height < 100} return

    set cx [expr {$width / 2.0}]
    set cy [expr {$height / 2.0}]
    set outer_radius [expr {min($width, $height) / 2.0 - 60}]
    set inner_radius [expr {$outer_radius - 15}]

    set n [llength $chord_nodes]
    if {$n == 0} return

    # Calculate angle per node (with small gap)
    set gap_angle [expr {0.02}]  ;# Small gap between segments
    set total_gap [expr {$gap_angle * $n}]
    set available_angle [expr {2 * 3.14159265 - $total_gap}]
    set angle_per_node [expr {$available_angle / $n}]

    # Build position lookup
    array set node_pos {}
    array set node_angles {}

    set angle 0
    foreach node $chord_nodes {
        # Node structure: [key chain resid resname segname selection degree]
        lassign $node key chain resid resname segname selection degree

        set start_angle $angle
        set end_angle [expr {$angle + $angle_per_node}]
        set mid_angle [expr {($start_angle + $end_angle) / 2.0}]

        set node_angles($key) [list $start_angle $end_angle $mid_angle]

        # Position for chord endpoints (at inner radius)
        set x [expr {$cx + $inner_radius * cos($mid_angle - 3.14159265/2)}]
        set y [expr {$cy + $inner_radius * sin($mid_angle - 3.14159265/2)}]
        set node_pos($key) [list $x $y]

        # Draw arc segment - use chain or segname coloring based on setting
        if {$chord_node_color eq "segname" && $segname ne ""} {
            set color [get_segname_color $segname]
        } else {
            set color [get_chain_color $chain]
        }

        # Convert to degrees for arc
        set start_deg [expr {90 - $start_angle * 180 / 3.14159265}]
        set extent_deg [expr {-$angle_per_node * 180 / 3.14159265}]

        $chord_canvas create arc \
            [expr {$cx - $outer_radius}] [expr {$cy - $outer_radius}] \
            [expr {$cx + $outer_radius}] [expr {$cy + $outer_radius}] \
            -start $start_deg -extent $extent_deg \
            -style arc -outline $color -width 12 \
            -tags [list segment "segment_$key"]

        # Draw inner arc (slightly different shade)
        $chord_canvas create arc \
            [expr {$cx - $inner_radius}] [expr {$cy - $inner_radius}] \
            [expr {$cx + $inner_radius}] [expr {$cy + $inner_radius}] \
            -start $start_deg -extent $extent_deg \
            -style arc -outline "#ffffff" -width 2 \
            -tags [list segment_inner]

        # Label
        if {$chord_show_labels} {
            set label_radius [expr {$outer_radius + 15}]
            set label_x [expr {$cx + $label_radius * cos($mid_angle - 3.14159265/2)}]
            set label_y [expr {$cy + $label_radius * sin($mid_angle - 3.14159265/2)}]

            # Determine anchor based on position
            set anchor "w"
            if {$label_x < $cx - 10} {
                set anchor "e"
            } elseif {$label_x > $cx + 10} {
                set anchor "w"
            } else {
                set anchor [expr {$label_y < $cy ? "s" : "n"}]
            }

            # Rotate label for readability
            set label_angle [expr {($mid_angle - 3.14159265/2) * 180 / 3.14159265}]
            if {$label_angle > 90 || $label_angle < -90} {
                set label_angle [expr {$label_angle + 180}]
            }

            $chord_canvas create text $label_x $label_y \
                -text "${resname}${resid}" -anchor $anchor -font SmallFont \
                -fill "#333333" -tags [list label "label_$key"]
        }

        set angle [expr {$angle + $angle_per_node + $gap_angle}]
    }

    # Draw chords (edges)
    draw_chord_edges node_pos $cx $cy

    # Raise segments above chords
    $chord_canvas raise segment
    $chord_canvas raise label
}

proc ::Interactions::Tabs::draw_chord_edges {pos_name cx cy} {
    variable chord_canvas
    variable chord_edges

    upvar $pos_name node_pos

    set pers_min [::Interactions::Config::get persistenceMin]
    set pers_max [::Interactions::Config::get persistenceMax]
    set range [expr {$pers_max - $pers_min}]
    if {$range <= 0} { set range 100.0 }

    foreach edge $chord_edges {
        set key_a "[dict get $edge chainA]:[dict get $edge residA]"
        set key_b "[dict get $edge chainB]:[dict get $edge residB]"

        if {![info exists node_pos($key_a)] || ![info exists node_pos($key_b)]} continue

        lassign $node_pos($key_a) x1 y1
        lassign $node_pos($key_b) x2 y2

        set type [dict get $edge type]
        set color [::Interactions::Theme::get_interaction_color $type]

        set persistence 50.0
        if {[dict exists $edge persistence]} {
            set persistence [dict get $edge persistence]
        }

        set normalized [expr {($persistence - $pers_min) / $range}]
        set line_width [expr {1 + 3 * $normalized}]

        # Alpha based on persistence
        set alpha [expr {int(40 + 160 * $normalized)}]

        # Draw quadratic bezier curve through center
        # Control point is pulled toward center
        set ctrl_x [expr {$cx + ($x1 + $x2 - 2*$cx) * 0.1}]
        set ctrl_y [expr {$cy + ($y1 + $y2 - 2*$cy) * 0.1}]

        # Create smooth curve
        $chord_canvas create line $x1 $y1 $ctrl_x $ctrl_y $x2 $y2 \
            -fill $color -width $line_width -smooth true \
            -tags [list chord "chord_${key_a}_${key_b}"]
    }
}

################################################################################
# Event Handlers
################################################################################

proc ::Interactions::Tabs::on_chord_resize {width height} {
    after cancel [namespace code draw_chord]
    after 150 [namespace code draw_chord]
}

proc ::Interactions::Tabs::on_chord_motion {x y} {
    variable chord_canvas
    variable chord_nodes
    variable chord_edges

    set item [$chord_canvas find withtag current]
    if {$item eq ""} {
        hide_chord_tooltip
        # Restore chord colors instead of making them disappear
        restore_chord_colors
        return
    }

    set tags [$chord_canvas gettags $item]

    # Check if hovering over a segment
    foreach tag $tags {
        if {[string match "segment_*" $tag]} {
            set key [string range $tag 8 end]
            show_chord_node_tooltip $x $y $key
            highlight_chord_edges $key
            return
        }
    }

    # Check if hovering over a chord
    foreach tag $tags {
        if {[string match "chord_*" $tag]} {
            show_chord_edge_tooltip $x $y $tag
            return
        }
    }

    # Not hovering over segment or chord, restore colors
    hide_chord_tooltip
    restore_chord_colors
}

proc ::Interactions::Tabs::highlight_chord_edges {key} {
    variable chord_canvas
    variable chord_edges

    # Dim all chords
    $chord_canvas itemconfigure chord -fill "#eeeeee"

    # Highlight chords connected to this node and raise them
    foreach edge $chord_edges {
        set key_a "[dict get $edge chainA]:[dict get $edge residA]"
        set key_b "[dict get $edge chainB]:[dict get $edge residB]"

        if {$key_a eq $key || $key_b eq $key} {
            set type [dict get $edge type]
            set color [::Interactions::Theme::get_interaction_color $type]
            set chord_tag "chord_${key_a}_${key_b}"
            $chord_canvas itemconfigure $chord_tag -fill $color
            # Raise highlighted chord above dimmed chords
            $chord_canvas raise $chord_tag chord
        }
    }

    # Ensure segments stay on top
    $chord_canvas raise segment
}

proc ::Interactions::Tabs::restore_chord_colors {} {
    variable chord_canvas
    variable chord_edges

    # Restore original colors for all chords
    foreach edge $chord_edges {
        set key_a "[dict get $edge chainA]:[dict get $edge residA]"
        set key_b "[dict get $edge chainB]:[dict get $edge residB]"
        set type [dict get $edge type]
        set color [::Interactions::Theme::get_interaction_color $type]
        $chord_canvas itemconfigure "chord_${key_a}_${key_b}" -fill $color
    }
}

proc ::Interactions::Tabs::show_chord_node_tooltip {x y key} {
    variable chord_canvas
    variable chord_nodes
    variable chord_node_color

    set info ""
    foreach node $chord_nodes {
        if {[lindex $node 0] eq $key} {
            # Node structure: [key chain resid resname segname selection degree]
            lassign $node k chain resid resname segname selection degree
            set sel_label [expr {$selection eq "A" ? "Selection A" : "Selection B"}]
            set info "$sel_label\n${resname}${resid} (Chain $chain)"
            if {$segname ne "" && $chord_node_color eq "segname"} {
                append info "\nSegment: $segname"
            }
            append info "\nConnections: $degree"
            break
        }
    }

    if {$info eq ""} return

    set canvas_x [expr {[winfo rootx $chord_canvas] + $x + 15}]
    set canvas_y [expr {[winfo rooty $chord_canvas] + $y + 15}]

    set tip .chord_tooltip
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

proc ::Interactions::Tabs::show_chord_edge_tooltip {x y tag} {
    variable chord_canvas
    variable chord_edges

    # Parse tag to get keys (format: chord_CHAIN:RESID_CHAIN:RESID)
    # Use greedy match for first key, anchored at last colon-digit pair for second
    if {![regexp {^chord_(.+:\d+)_(.+:\d+)$} $tag -> key_a key_b]} {
        return
    }

    set info ""
    foreach edge $chord_edges {
        set ka "[dict get $edge chainA]:[dict get $edge residA]"
        set kb "[dict get $edge chainB]:[dict get $edge residB]"

        if {$ka eq $key_a && $kb eq $key_b} {
            set type [dict get $edge type]
            set resA "[dict get $edge resnameA][dict get $edge residA]"
            set resB "[dict get $edge resnameB][dict get $edge residB]"

            set type_label [string totitle $type]
            if {$type eq "hbond"} { set type_label "H-bond" }
            if {$type eq "salt"} { set type_label "Salt bridge" }

            set info "$type_label\n$resA - $resB"

            if {[dict exists $edge persistence]} {
                set pers [dict get $edge persistence]
                append info "\nPersistence: [format %.1f $pers]%"
            }
            break
        }
    }

    if {$info eq ""} return

    set canvas_x [expr {[winfo rootx $chord_canvas] + $x + 15}]
    set canvas_y [expr {[winfo rooty $chord_canvas] + $y + 15}]

    set tip .chord_tooltip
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

proc ::Interactions::Tabs::hide_chord_tooltip {} {
    variable chord_canvas

    set tip .chord_tooltip
    if {[winfo exists $tip]} {
        wm withdraw $tip
    }

    # Reset chord colors
    if {$chord_canvas ne "" && [winfo exists $chord_canvas]} {
        # Will be reset on next motion event
    }
}

################################################################################
# Placeholder
################################################################################

proc ::Interactions::Tabs::show_chord_placeholder {} {
    variable chord_canvas

    if {$chord_canvas eq "" || ![winfo exists $chord_canvas]} {
        return
    }

    $chord_canvas delete all
    set width [winfo width $chord_canvas]
    set height [winfo height $chord_canvas]

    $chord_canvas create text [expr {$width / 2}] [expr {$height / 2}] \
        -text "No interaction data.\nRun analysis to see chord diagram." \
        -font BodyFont -fill gray -justify center -tags placeholder
}

proc ::Interactions::Tabs::hide_chord_placeholder {} {
    variable chord_canvas

    if {$chord_canvas ne "" && [winfo exists $chord_canvas]} {
        $chord_canvas delete placeholder
    }
}

puts "Interactions::Tabs::Chord module loaded"
