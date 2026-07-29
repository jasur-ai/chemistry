################################################################################
# Barplot Tab Module
# Displays pair interactions as horizontal bars sorted by persistence
# With colormap options for persistence-based coloring
################################################################################

namespace eval ::Interactions::Tabs {
    variable barplot_canvas ""
    variable barplot_frame ""
    variable barplot_colormap "viridis"
    variable barplot_max_bars 50
    variable barplot_scroll_frame ""
}

################################################################################
# Tab Creation
################################################################################

proc ::Interactions::Tabs::create_barplot_tab {notebook} {
    variable barplot_canvas
    variable barplot_frame

    set tab [ttk::frame $notebook.barplot -padding 0]
    $notebook add $tab -text "Barplot"

    grid rowconfigure $tab 0 -weight 0
    grid rowconfigure $tab 1 -weight 1
    grid columnconfigure $tab 0 -weight 1

    # Controls frame at top
    set controls [ttk::frame $tab.controls]
    grid $controls -row 0 -column 0 -sticky ew -padx 5 -pady {5 2}

    # Colormap selector
    ttk::label $controls.cmap_lbl -text "Colormap:" -font BodyFont
    pack $controls.cmap_lbl -side left -padx {0 4}

    ttk::combobox $controls.cmap -textvariable ::Interactions::Tabs::barplot_colormap \
        -values {viridis hot rainbow blues grayscale} -state readonly -width 10 -font BodyFont
    pack $controls.cmap -side left -padx {0 12}
    bind $controls.cmap <<ComboboxSelected>> {::Interactions::Tabs::draw_barplot}

    # Max bars
    ttk::label $controls.max_lbl -text "Max bars:" -font BodyFont
    pack $controls.max_lbl -side left -padx {0 4}

    spinbox $controls.max -from 10 -to 200 -increment 10 -width 4 \
        -textvariable ::Interactions::Tabs::barplot_max_bars \
        -font BodyFont -command {::Interactions::Tabs::draw_barplot}
    pack $controls.max -side left -padx {0 12}
    bind $controls.max <Return> {::Interactions::Tabs::draw_barplot}

    # Separator
    ttk::separator $controls.sep1 -orient vertical
    pack $controls.sep1 -side left -fill y -padx 8 -pady 2

    # Type filters
    ttk::label $controls.type_lbl -text "Types:" -font BodyFont
    pack $controls.type_lbl -side left -padx {0 4}

    ttk::checkbutton $controls.hb -text "H-bonds" \
        -variable ::Interactions::Config::settings(showHbonds) \
        -command {::Interactions::Tabs::draw_barplot}
    pack $controls.hb -side left -padx 2

    ttk::checkbutton $controls.salt -text "Salt" \
        -variable ::Interactions::Config::settings(showSalt) \
        -command {::Interactions::Tabs::draw_barplot}
    pack $controls.salt -side left -padx 2

    ttk::checkbutton $controls.cont -text "Contacts" \
        -variable ::Interactions::Config::settings(showContacts) \
        -command {::Interactions::Tabs::draw_barplot}
    pack $controls.cont -side left -padx 2

    # Create frame for barplot canvas with scrollbar
    set barplot_frame [ttk::frame $tab.frame]
    grid $barplot_frame -row 1 -column 0 -sticky nsew -padx 5 -pady 5

    grid rowconfigure $barplot_frame 0 -weight 1
    grid columnconfigure $barplot_frame 0 -weight 1

    # Barplot canvas with scrollbar
    set barplot_canvas [canvas $barplot_frame.canvas -bg white \
        -highlightthickness 0]

    set vsb [ttk::scrollbar $barplot_frame.vsb -orient vertical \
        -command "$barplot_canvas yview"]

    $barplot_canvas configure -yscrollcommand "$vsb set"

    grid $barplot_canvas -row 0 -column 0 -sticky nsew
    grid $vsb -row 0 -column 1 -sticky ns

    # Bind resize and mouse wheel
    bind $barplot_canvas <Configure> [list ::Interactions::Tabs::on_barplot_resize %w %h]
    bind $barplot_canvas <MouseWheel> [list ::Interactions::Tabs::on_barplot_scroll %D]
    bind $barplot_canvas <Button-4> [list $barplot_canvas yview scroll -1 units]
    bind $barplot_canvas <Button-5> [list $barplot_canvas yview scroll 1 units]

    # Show placeholder
    show_barplot_placeholder

    return $tab
}

################################################################################
# Barplot Drawing
################################################################################

proc ::Interactions::Tabs::draw_barplot {} {
    variable barplot_canvas
    variable barplot_colormap
    variable barplot_max_bars

    if {$barplot_canvas eq "" || ![winfo exists $barplot_canvas]} {
        return
    }

    # Get filtered interactions
    set interactions [get_filtered_barplot_interactions]

    if {[llength $interactions] == 0} {
        show_barplot_placeholder
        return
    }

    hide_barplot_placeholder

    # Sort by persistence (descending)
    set sorted [lsort -decreasing -command compare_persistence $interactions]

    # Limit to max bars
    if {[llength $sorted] > $barplot_max_bars} {
        set sorted [lrange $sorted 0 [expr {$barplot_max_bars - 1}]]
    }

    # Clear canvas
    $barplot_canvas delete all

    # Get canvas dimensions
    set width [winfo width $barplot_canvas]
    set height [winfo height $barplot_canvas]

    if {$width < 100} {
        return
    }

    # Define layout
    set margin_left 150
    set margin_right 80
    set margin_top 40
    set margin_bottom 40
    set bar_height 18
    set bar_spacing 4

    set plot_width [expr {$width - $margin_left - $margin_right}]
    set n_bars [llength $sorted]
    set total_height [expr {$margin_top + $n_bars * ($bar_height + $bar_spacing) + $margin_bottom}]

    # Configure scroll region
    $barplot_canvas configure -scrollregion [list 0 0 $width $total_height]

    # Draw title
    $barplot_canvas create text [expr {$width / 2}] 15 \
        -text "Pair Interactions by Persistence" -anchor n -font HeaderFont

    # Draw bars
    set y $margin_top
    foreach interaction $sorted {
        set residA [dict get $interaction residA]
        set chainA [dict get $interaction chainA]
        set resnameA [dict get $interaction resnameA]
        set residB [dict get $interaction residB]
        set chainB [dict get $interaction chainB]
        set resnameB [dict get $interaction resnameB]
        set type [dict get $interaction type]

        set persistence 0
        if {[dict exists $interaction persistence]} {
            set persistence [dict get $interaction persistence]
        }

        # Create label
        set label "${resnameA}${residA}:${chainA} - ${resnameB}${residB}:${chainB}"

        # Draw label
        $barplot_canvas create text [expr {$margin_left - 5}] [expr {$y + $bar_height / 2}] \
            -text $label -anchor e -font SmallFont -fill "#333333"

        # Get persistence range for normalization
        set pers_min [::Interactions::Config::get persistenceMin]
        set pers_max [::Interactions::Config::get persistenceMax]

        # Calculate bar width (relative to filter range)
        set range [expr {$pers_max - $pers_min}]
        if {$range <= 0} { set range 100.0 }
        set bar_width [expr {max(0, $plot_width * ($persistence - $pers_min) / $range)}]

        # Get color from colormap (normalized to filter range)
        set normalized [expr {($persistence - $pers_min) / $range}]
        set normalized [expr {max(0.0, min(1.0, $normalized))}]
        set color [::Interactions::ColorMap::value_to_color $normalized $barplot_colormap]

        # Draw bar
        $barplot_canvas create rectangle $margin_left $y \
            [expr {$margin_left + $bar_width}] [expr {$y + $bar_height}] \
            -fill $color -outline [::Interactions::ColorMap::darken_color $color 0.8] \
            -tags "bar_$residA$chainA$residB$chainB"

        # Draw type indicator
        set type_color [::Interactions::Theme::get_interaction_color $type]
        $barplot_canvas create rectangle \
            [expr {$margin_left - 12}] [expr {$y + 2}] \
            [expr {$margin_left - 4}] [expr {$y + $bar_height - 2}] \
            -fill $type_color -outline ""

        # Draw persistence value
        $barplot_canvas create text [expr {$margin_left + $bar_width + 5}] \
            [expr {$y + $bar_height / 2}] \
            -text [format "%.1f%%" $persistence] -anchor w -font SmallFont -fill "#666666"

        incr y [expr {$bar_height + $bar_spacing}]
    }

    # Draw colorbar legend
    draw_barplot_colorbar $width $margin_top
}

proc ::Interactions::Tabs::draw_barplot_colorbar {width margin_top} {
    variable barplot_canvas
    variable barplot_colormap

    # Get persistence range for colorbar labels
    set pers_min [::Interactions::Config::get persistenceMin]
    set pers_max [::Interactions::Config::get persistenceMax]

    set cb_x [expr {$width - 60}]
    set cb_y $margin_top
    set cb_width 15
    set cb_height 100

    # Draw gradient
    for {set i 0} {$i < $cb_height} {incr i} {
        set normalized [expr {1.0 - $i / double($cb_height)}]
        set color [::Interactions::ColorMap::value_to_color $normalized $barplot_colormap]
        $barplot_canvas create line $cb_x [expr {$cb_y + $i}] \
            [expr {$cb_x + $cb_width}] [expr {$cb_y + $i}] -fill $color
    }

    # Draw border
    $barplot_canvas create rectangle $cb_x $cb_y \
        [expr {$cb_x + $cb_width}] [expr {$cb_y + $cb_height}] \
        -outline "#888888"

    # Draw labels (using persistence range boundaries)
    $barplot_canvas create text [expr {$cb_x + $cb_width / 2}] [expr {$cb_y - 5}] \
        -text [format "%.0f%%" $pers_max] -anchor s -font SmallFont
    $barplot_canvas create text [expr {$cb_x + $cb_width / 2}] [expr {$cb_y + $cb_height + 5}] \
        -text [format "%.0f%%" $pers_min] -anchor n -font SmallFont
}

################################################################################
# Data Extraction
################################################################################

proc ::Interactions::Tabs::get_filtered_barplot_interactions {} {
    set interactions [::Interactions::Data::retrieve interactions]
    set filtered {}

    set show_hb [::Interactions::Config::get showHbonds]
    set show_salt [::Interactions::Config::get showSalt]
    set show_cont [::Interactions::Config::get showContacts]

    # Get persistence range filter
    set pers_min [::Interactions::Config::get persistenceMin]
    set pers_max [::Interactions::Config::get persistenceMax]

    foreach interaction $interactions {
        set type [dict get $interaction type]

        if {$type eq "hbond" && !$show_hb} continue
        if {$type eq "salt" && !$show_salt} continue
        if {$type eq "contact" && !$show_cont} continue

        # Only include interactions with persistence
        if {[dict exists $interaction persistence]} {
            set persistence [dict get $interaction persistence]

            # Apply persistence range filter
            if {$persistence < $pers_min || $persistence > $pers_max} continue

            lappend filtered $interaction
        }
    }

    return $filtered
}

proc ::Interactions::Tabs::compare_persistence {a b} {
    set pa 0
    set pb 0
    if {[dict exists $a persistence]} {
        set pa [dict get $a persistence]
    }
    if {[dict exists $b persistence]} {
        set pb [dict get $b persistence]
    }
    if {$pa > $pb} { return 1 }
    if {$pa < $pb} { return -1 }
    return 0
}

################################################################################
# Event Handlers
################################################################################

proc ::Interactions::Tabs::on_barplot_resize {width height} {
    after cancel [namespace code draw_barplot]
    after 100 [namespace code draw_barplot]
}

proc ::Interactions::Tabs::on_barplot_scroll {delta} {
    variable barplot_canvas
    # Normalize delta: macOS gives +-1, Linux/Windows gives +-120
    if {abs($delta) >= 120} {
        set units [expr {-$delta / 120}]
    } else {
        set units [expr {$delta > 0 ? -1 : 1}]
    }
    $barplot_canvas yview scroll $units units
}

################################################################################
# Placeholder
################################################################################

proc ::Interactions::Tabs::show_barplot_placeholder {} {
    variable barplot_canvas

    if {$barplot_canvas eq "" || ![winfo exists $barplot_canvas]} {
        return
    }

    $barplot_canvas delete all
    set width [winfo width $barplot_canvas]
    set height [winfo height $barplot_canvas]

    $barplot_canvas create text [expr {$width / 2}] [expr {$height / 2}] \
        -text "No barplot data.\nRun trajectory analysis to see results." \
        -font BodyFont -fill gray -justify center -tags placeholder
}

proc ::Interactions::Tabs::hide_barplot_placeholder {} {
    variable barplot_canvas

    if {$barplot_canvas ne "" && [winfo exists $barplot_canvas]} {
        $barplot_canvas delete placeholder
    }
}

################################################################################
# Update function (called after analysis)
################################################################################

proc ::Interactions::Tabs::update_barplot {} {
    draw_barplot
}

################################################################################
# Canvas Accessor
################################################################################

proc ::Interactions::Tabs::get_barplot_canvas {} {
    variable barplot_canvas
    return $barplot_canvas
}

puts "Interactions::Tabs::Barplot module loaded"
