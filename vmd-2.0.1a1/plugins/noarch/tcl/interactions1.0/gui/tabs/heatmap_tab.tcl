################################################################################
# Heatmap Tab Module
# Displays residue-residue contact heatmap
################################################################################

namespace eval ::Interactions::Tabs {
    variable heatmap_canvas ""
    variable heatmap_frame ""
    variable colorbar_canvas ""

    # Zoom state
    variable heatmap_zoom 1.0
    variable heatmap_min_zoom 0.5
    variable heatmap_max_zoom 10.0
    variable heatmap_zoom_step 1.2

    # Colormap
    variable heatmap_colormap "viridis"

    # Pan state
    variable heatmap_pan_x 0
    variable heatmap_pan_y 0

    # Selection mode for zoom-to-region
    variable heatmap_selection_mode 0
    variable heatmap_sel_start_x 0
    variable heatmap_sel_start_y 0
    variable heatmap_sel_rect ""

    # Current displayed data (may be filtered)
    variable heatmap_display_data {}
    variable heatmap_display_resinfo_a {}
    variable heatmap_display_resinfo_b {}

    # Grid display
    variable heatmap_show_grid 0
}

################################################################################
# Tab Creation
################################################################################

proc ::Interactions::Tabs::create_heatmap_tab {notebook} {
    variable heatmap_canvas
    variable heatmap_frame
    variable colorbar_canvas

    set tab [ttk::frame $notebook.heatmap -padding 0]
    $notebook add $tab -text "Heatmap"

    grid rowconfigure $tab 0 -weight 0
    grid rowconfigure $tab 1 -weight 1
    grid columnconfigure $tab 0 -weight 1
    grid columnconfigure $tab 1 -weight 0

    # Controls frame at top for type selection
    set controls [ttk::frame $tab.controls]
    grid $controls -row 0 -column 0 -columnspan 2 -sticky ew -padx 5 -pady {5 2}

    ttk::label $controls.lbl -text "Show:" -font BodyFont
    pack $controls.lbl -side left -padx {0 8}

    ttk::checkbutton $controls.hb -text "H-bonds" \
        -variable ::Interactions::Config::settings(heatmapShowHbonds) \
        -command {::Interactions::Tabs::draw_heatmap}
    pack $controls.hb -side left -padx 4

    ttk::checkbutton $controls.salt -text "Salt bridges" \
        -variable ::Interactions::Config::settings(heatmapShowSalt) \
        -command {::Interactions::Tabs::draw_heatmap}
    pack $controls.salt -side left -padx 4

    ttk::checkbutton $controls.cont -text "Contacts" \
        -variable ::Interactions::Config::settings(heatmapShowContacts) \
        -command {::Interactions::Tabs::draw_heatmap}
    pack $controls.cont -side left -padx 4

    ttk::button $controls.all -text "All" -width 4 -command {
        ::Interactions::Config::setval heatmapShowHbonds 1
        ::Interactions::Config::setval heatmapShowSalt 1
        ::Interactions::Config::setval heatmapShowContacts 1
        ::Interactions::Tabs::draw_heatmap
    }
    pack $controls.all -side left -padx {12 0}

    ttk::checkbutton $controls.hide_empty -text "Hide empty" \
        -variable ::Interactions::Config::settings(heatmapHideEmpty) \
        -command {::Interactions::Tabs::draw_heatmap}
    pack $controls.hide_empty -side left -padx {12 0}

    ttk::checkbutton $controls.show_grid -text "Grid" \
        -variable ::Interactions::Tabs::heatmap_show_grid \
        -command {::Interactions::Tabs::draw_heatmap}
    pack $controls.show_grid -side left -padx {8 0}

    # Separator
    ttk::separator $controls.sep1 -orient vertical
    pack $controls.sep1 -side left -fill y -padx 12 -pady 2

    # Zoom controls with PNG icons (fallback to text)
    ttk::label $controls.zoom_lbl -text "Zoom:" -font BodyFont
    pack $controls.zoom_lbl -side left -padx {0 4}

    # Zoom out button
    if {[::Interactions::Icons::exists zoom_out]} {
        ttk::button $controls.zoom_out -image [::Interactions::Icons::get zoom_out small] \
            -command {::Interactions::Tabs::heatmap_zoom_out}
    } else {
        ttk::button $controls.zoom_out -text [::Interactions::Icons::get_unicode zoom_out] -width 3 \
            -command {::Interactions::Tabs::heatmap_zoom_out}
    }
    pack $controls.zoom_out -side left -padx 1

    ttk::label $controls.zoom_val -textvariable ::Interactions::Tabs::heatmap_zoom_display \
        -font BodyFont -width 5 -anchor center
    pack $controls.zoom_val -side left -padx 2

    # Zoom in button
    if {[::Interactions::Icons::exists zoom_in]} {
        ttk::button $controls.zoom_in -image [::Interactions::Icons::get zoom_in small] \
            -command {::Interactions::Tabs::heatmap_zoom_in}
    } else {
        ttk::button $controls.zoom_in -text [::Interactions::Icons::get_unicode zoom_in] -width 3 \
            -command {::Interactions::Tabs::heatmap_zoom_in}
    }
    pack $controls.zoom_in -side left -padx 1

    # Fit to screen button
    if {[::Interactions::Icons::exists fit_screen]} {
        ttk::button $controls.zoom_fit -image [::Interactions::Icons::get fit_screen small] \
            -command {::Interactions::Tabs::heatmap_zoom_fit}
    } else {
        ttk::button $controls.zoom_fit -text [::Interactions::Icons::get_unicode fit_screen] -width 3 \
            -command {::Interactions::Tabs::heatmap_zoom_fit}
    }
    pack $controls.zoom_fit -side left -padx {4 0}

    # Selection/region zoom button
    if {[::Interactions::Icons::exists select_all]} {
        ttk::button $controls.zoom_selection -image [::Interactions::Icons::get select_all small] \
            -command {::Interactions::Tabs::heatmap_toggle_selection_mode}
    } else {
        ttk::button $controls.zoom_selection -text [::Interactions::Icons::get_unicode select_all] -width 3 \
            -command {::Interactions::Tabs::heatmap_toggle_selection_mode}
    }
    pack $controls.zoom_selection -side left -padx {4 0}

    # Separator
    ttk::separator $controls.sep2 -orient vertical
    pack $controls.sep2 -side left -fill y -padx 12 -pady 2

    # Colormap selector
    ttk::label $controls.cmap_lbl -text "Colormap:" -font BodyFont
    pack $controls.cmap_lbl -side left -padx {0 4}

    ttk::combobox $controls.cmap -textvariable ::Interactions::Tabs::heatmap_colormap \
        -values {viridis hot rainbow blues grayscale} -state readonly -width 10 -font BodyFont
    pack $controls.cmap -side left -padx {0 4}
    bind $controls.cmap <<ComboboxSelected>> {::Interactions::Tabs::draw_heatmap}

    # Initialize zoom display
    set ::Interactions::Tabs::heatmap_zoom_display "100%"

    # Create frame for heatmap canvas
    set heatmap_frame [ttk::frame $tab.frame]
    grid $heatmap_frame -row 1 -column 0 -sticky nsew -padx 5 -pady 5

    grid rowconfigure $heatmap_frame 0 -weight 1
    grid columnconfigure $heatmap_frame 0 -weight 1

    # Heatmap canvas with scrollbars
    set heatmap_canvas [canvas $heatmap_frame.canvas -bg white \
        -highlightthickness 0]

    set vsb [ttk::scrollbar $heatmap_frame.vsb -orient vertical \
        -command "$heatmap_canvas yview"]
    set hsb [ttk::scrollbar $heatmap_frame.hsb -orient horizontal \
        -command "$heatmap_canvas xview"]

    $heatmap_canvas configure -yscrollcommand "$vsb set" -xscrollcommand "$hsb set"

    grid $heatmap_canvas -row 0 -column 0 -sticky nsew
    grid $vsb -row 0 -column 1 -sticky ns
    grid $hsb -row 1 -column 0 -sticky ew

    # Colorbar frame
    set colorbar_frame [ttk::frame $tab.colorbar]
    grid $colorbar_frame -row 1 -column 1 -sticky ns -padx {0 10} -pady 5

    ttk::label $colorbar_frame.title -text "Persistence\n(%)" \
        -font SmallFont -justify center
    pack $colorbar_frame.title -side top -pady 5

    set colorbar_width [::Interactions::Theme::get_colorbar_width]
    set colorbar_canvas [canvas $colorbar_frame.bar -width $colorbar_width \
        -height 200 -highlightthickness 0]
    pack $colorbar_canvas -side top -fill y -expand 1 -pady 5

    # Bind resize
    bind $heatmap_canvas <Configure> [list ::Interactions::Tabs::on_heatmap_resize %w %h]

    # Bind mouse motion for tooltips
    bind $heatmap_canvas <Motion> [list ::Interactions::Tabs::on_heatmap_motion %x %y]
    bind $heatmap_canvas <Leave> [list ::Interactions::Tabs::hide_heatmap_tooltip]

    # Bind mouse wheel for zoom
    bind $heatmap_canvas <MouseWheel> [list ::Interactions::Tabs::on_heatmap_mousewheel %D %x %y]
    bind $heatmap_canvas <Button-4> [list ::Interactions::Tabs::on_heatmap_mousewheel 120 %x %y]
    bind $heatmap_canvas <Button-5> [list ::Interactions::Tabs::on_heatmap_mousewheel -120 %x %y]

    # Bind Ctrl+MouseWheel for zoom (alternative)
    bind $heatmap_canvas <Control-MouseWheel> [list ::Interactions::Tabs::on_heatmap_mousewheel %D %x %y]

    # Bind middle mouse button for panning
    bind $heatmap_canvas <ButtonPress-2> [list ::Interactions::Tabs::on_heatmap_pan_start %x %y]
    bind $heatmap_canvas <B2-Motion> [list ::Interactions::Tabs::on_heatmap_pan_move %x %y]

    # Bind left mouse button for region selection (when in selection mode)
    bind $heatmap_canvas <ButtonPress-1> [list ::Interactions::Tabs::on_heatmap_select_start %x %y]
    bind $heatmap_canvas <B1-Motion> [list ::Interactions::Tabs::on_heatmap_select_drag %x %y]
    bind $heatmap_canvas <ButtonRelease-1> [list ::Interactions::Tabs::on_heatmap_select_end %x %y]

    # Show placeholder
    show_heatmap_placeholder

    return $tab
}

################################################################################
# Heatmap Drawing
################################################################################

proc ::Interactions::Tabs::draw_heatmap {} {
    variable heatmap_canvas
    variable colorbar_canvas
    variable heatmap_zoom
    variable heatmap_colormap

    if {$heatmap_canvas eq "" || ![winfo exists $heatmap_canvas]} {
        return
    }

    # Get residue info
    set residues_a [::Interactions::Data::retrieve residues_a]
    set residues_b [::Interactions::Data::retrieve residues_b]
    set resinfo_a [::Interactions::Data::retrieve resinfo_a]
    set resinfo_b [::Interactions::Data::retrieve resinfo_b]

    if {[llength $residues_a] == 0 || [llength $residues_b] == 0} {
        show_heatmap_placeholder
        return
    }

    # Build heatmap matrix from filtered interactions (respects heatmap type filters)
    set filtered_interactions [::Interactions::Data::get_filtered_interactions_for_heatmap]
    set heatmap_data [::Interactions::Data::build_heatmap_matrix $filtered_interactions $residues_a $residues_b]

    if {[llength $heatmap_data] == 0} {
        show_heatmap_placeholder
        return
    }

    # Check if we should filter out empty rows/columns
    set hide_empty [::Interactions::Config::get heatmapHideEmpty]

    if {$hide_empty} {
        # Find non-empty rows and columns
        set non_empty_rows {}
        set non_empty_cols {}

        set orig_n_rows [llength $heatmap_data]
        set orig_n_cols [llength [lindex $heatmap_data 0]]

        # Find rows with at least one non-zero value
        for {set r 0} {$r < $orig_n_rows} {incr r} {
            set row [lindex $heatmap_data $r]
            foreach val $row {
                if {$val > 0} {
                    lappend non_empty_rows $r
                    break
                }
            }
        }

        # Find columns with at least one non-zero value
        for {set c 0} {$c < $orig_n_cols} {incr c} {
            for {set r 0} {$r < $orig_n_rows} {incr r} {
                set val [lindex [lindex $heatmap_data $r] $c]
                if {$val > 0} {
                    lappend non_empty_cols $c
                    break
                }
            }
        }

        # Build filtered data
        if {[llength $non_empty_rows] == 0 || [llength $non_empty_cols] == 0} {
            show_heatmap_placeholder
            return
        }

        set filtered_data {}
        set filtered_resinfo_a {}
        set filtered_resinfo_b {}

        foreach r $non_empty_rows {
            set new_row {}
            foreach c $non_empty_cols {
                lappend new_row [lindex [lindex $heatmap_data $r] $c]
            }
            lappend filtered_data $new_row
            lappend filtered_resinfo_a [lindex $resinfo_a $r]
        }

        foreach c $non_empty_cols {
            lappend filtered_resinfo_b [lindex $resinfo_b $c]
        }

        # Use filtered data
        set heatmap_data $filtered_data
        set resinfo_a $filtered_resinfo_a
        set resinfo_b $filtered_resinfo_b
    }

    # Store the currently displayed data for tooltip use
    variable heatmap_display_data
    variable heatmap_display_resinfo_a
    variable heatmap_display_resinfo_b
    set heatmap_display_data $heatmap_data
    set heatmap_display_resinfo_a $resinfo_a
    set heatmap_display_resinfo_b $resinfo_b

    hide_heatmap_placeholder

    # Clear canvas
    $heatmap_canvas delete all

    set n_rows [llength $heatmap_data]
    set n_cols [llength [lindex $heatmap_data 0]]

    # Get canvas dimensions
    set canvas_width [winfo width $heatmap_canvas]
    set canvas_height [winfo height $heatmap_canvas]

    # Define margins
    set margin_left 80
    set margin_right 20
    set margin_top 80
    set margin_bottom 20

    # Base cell size (at zoom 1.0, fit to canvas)
    set plot_width [expr {$canvas_width - $margin_left - $margin_right}]
    set plot_height [expr {$canvas_height - $margin_top - $margin_bottom}]

    set base_cell_w [expr {max(4, double($plot_width) / $n_cols)}]
    set base_cell_h [expr {max(4, double($plot_height) / $n_rows)}]

    # Apply zoom
    set cell_w [expr {$base_cell_w * $heatmap_zoom}]
    set cell_h [expr {$base_cell_h * $heatmap_zoom}]

    # Use persistence range for colormap boundaries
    set pers_min [::Interactions::Config::get persistenceMin]
    set pers_max [::Interactions::Config::get persistenceMax]
    set range [expr {$pers_max - $pers_min}]
    if {$range <= 0} { set range 100.0 }

    # Get grid setting
    variable heatmap_show_grid

    # Determine outline color for grid (only show if cells are big enough)
    set outline ""
    if {$heatmap_show_grid && $cell_w > 3 && $cell_h > 3} {
        set outline "#cccccc"
    }

    # Draw cells
    for {set r 0} {$r < $n_rows} {incr r} {
        set row [lindex $heatmap_data $r]
        for {set c 0} {$c < $n_cols} {incr c} {
            set val [lindex $row $c]

            set x1 [expr {$margin_left + $c * $cell_w}]
            set y1 [expr {$margin_top + $r * $cell_h}]
            set x2 [expr {$x1 + $cell_w}]
            set y2 [expr {$y1 + $cell_h}]

            # Zero-value cells always get white regardless of colormap
            if {$val <= 0} {
                set color "#ffffff"
            } else {
                # Get color (normalized to persistence range, using selected colormap)
                set normalized [expr {($val - $pers_min) / $range}]
                set normalized [expr {max(0.0, min(1.0, $normalized))}]
                set color [get_heatmap_color $normalized $heatmap_colormap]
            }

            $heatmap_canvas create rectangle $x1 $y1 $x2 $y2 \
                -fill $color -outline $outline \
                -tags [list cell "cell_${r}_${c}"]
        }
    }

    # Calculate label step based on zoom (show more labels when zoomed in)
    set visible_rows [expr {int($canvas_height / $cell_h)}]
    set visible_cols [expr {int($canvas_width / $cell_w)}]
    set row_label_step [expr {max(1, $n_rows / max(10, min(30, $visible_rows)))}]
    set col_label_step [expr {max(1, $n_cols / max(10, min(30, $visible_cols)))}]

    # Draw row labels (residues A)
    for {set r 0} {$r < $n_rows} {incr r $row_label_step} {
        set y [expr {$margin_top + ($r + 0.5) * $cell_h}]
        set label [lindex $resinfo_a $r]
        $heatmap_canvas create text [expr {$margin_left - 5}] $y \
            -text $label -anchor e -font SmallFont -fill "#333333" -tags labels
    }

    # Draw column labels (residues B)
    for {set c 0} {$c < $n_cols} {incr c $col_label_step} {
        set x [expr {$margin_left + ($c + 0.5) * $cell_w}]
        set label [lindex $resinfo_b $c]
        $heatmap_canvas create text $x [expr {$margin_top - 5}] \
            -text $label -anchor s -font SmallFont -fill "#333333" -angle 45 -tags labels
    }

    # Draw axis labels
    $heatmap_canvas create text 20 [expr {$margin_top + ($n_rows * $cell_h) / 2}] \
        -text "Selection A" -font BodyFont -angle 90 -anchor s -tags labels

    $heatmap_canvas create text [expr {$margin_left + ($n_cols * $cell_w) / 2}] 15 \
        -text "Selection B" -font BodyFont -anchor n -tags labels

    # Configure scroll region
    set total_width [expr {$margin_left + $n_cols * $cell_w + $margin_right}]
    set total_height [expr {$margin_top + $n_rows * $cell_h + $margin_bottom}]
    $heatmap_canvas configure -scrollregion [list 0 0 $total_width $total_height]

    # Store metadata for tooltips
    $heatmap_canvas configure -cursor crosshair

    # Draw colorbar (using persistence range and colormap)
    draw_colorbar $pers_min $pers_max
}

proc ::Interactions::Tabs::draw_colorbar {min_val max_val} {
    variable colorbar_canvas
    variable heatmap_colormap

    if {$colorbar_canvas eq "" || ![winfo exists $colorbar_canvas]} {
        return
    }

    $colorbar_canvas delete all

    set width [winfo width $colorbar_canvas]
    set height [winfo height $colorbar_canvas]

    if {$height < 20} { return }

    # Draw gradient
    set bar_x1 10
    set bar_x2 [expr {$width - 10}]
    set bar_y1 20
    set bar_y2 [expr {$height - 40}]
    set bar_height [expr {$bar_y2 - $bar_y1}]

    for {set y $bar_y1} {$y < $bar_y2} {incr y} {
        set normalized [expr {1.0 - double($y - $bar_y1) / $bar_height}]
        set color [get_heatmap_color $normalized $heatmap_colormap]
        $colorbar_canvas create line $bar_x1 $y $bar_x2 $y -fill $color
    }

    # Draw border
    $colorbar_canvas create rectangle $bar_x1 $bar_y1 $bar_x2 $bar_y2 \
        -outline "#888888" -width 1

    # Draw labels (using persistence range boundaries)
    $colorbar_canvas create text [expr {$width / 2}] [expr {$bar_y1 - 5}] \
        -text [format "%.0f%%" $max_val] -anchor s -font SmallFont

    $colorbar_canvas create text [expr {$width / 2}] [expr {$bar_y2 + 5}] \
        -text [format "%.0f%%" $min_val] -anchor n -font SmallFont
}

################################################################################
# Colormap Functions (reuse from barplot)
################################################################################

proc ::Interactions::Tabs::get_heatmap_color {normalized colormap} {
    # normalized is 0.0 to 1.0
    set n [expr {max(0.0, min(1.0, $normalized))}]

    switch $colormap {
        "viridis" { return [::Interactions::ColorMap::viridis_color $n] }
        "hot" { return [::Interactions::ColorMap::heat_color $n] }
        "rainbow" { return [::Interactions::ColorMap::rainbow_color $n] }
        "blues" { return [::Interactions::ColorMap::blues_color $n] }
        "grayscale" { return [::Interactions::ColorMap::grayscale_color $n] }
        default { return [::Interactions::ColorMap::viridis_color $n] }
    }
}

################################################################################
# Zoom Functions
################################################################################

proc ::Interactions::Tabs::heatmap_zoom_in {} {
    variable heatmap_zoom
    variable heatmap_max_zoom
    variable heatmap_zoom_step

    set new_zoom [expr {$heatmap_zoom * $heatmap_zoom_step}]
    if {$new_zoom <= $heatmap_max_zoom} {
        set heatmap_zoom $new_zoom
        update_heatmap_zoom_display
        draw_heatmap
    }
}

proc ::Interactions::Tabs::heatmap_zoom_out {} {
    variable heatmap_zoom
    variable heatmap_min_zoom
    variable heatmap_zoom_step

    set new_zoom [expr {$heatmap_zoom / $heatmap_zoom_step}]
    if {$new_zoom >= $heatmap_min_zoom} {
        set heatmap_zoom $new_zoom
        update_heatmap_zoom_display
        draw_heatmap
    }
}

proc ::Interactions::Tabs::heatmap_zoom_reset {} {
    variable heatmap_zoom
    set heatmap_zoom 1.0
    update_heatmap_zoom_display
    draw_heatmap
}

proc ::Interactions::Tabs::heatmap_zoom_fit {} {
    variable heatmap_zoom
    set heatmap_zoom 1.0
    update_heatmap_zoom_display
    draw_heatmap
}

proc ::Interactions::Tabs::update_heatmap_zoom_display {} {
    variable heatmap_zoom
    set ::Interactions::Tabs::heatmap_zoom_display [format "%.0f%%" [expr {$heatmap_zoom * 100}]]
}

proc ::Interactions::Tabs::on_heatmap_mousewheel {delta x y} {
    variable heatmap_canvas
    variable heatmap_zoom
    variable heatmap_min_zoom
    variable heatmap_max_zoom
    variable heatmap_zoom_step

    # Calculate new zoom
    if {$delta > 0} {
        set new_zoom [expr {$heatmap_zoom * $heatmap_zoom_step}]
    } else {
        set new_zoom [expr {$heatmap_zoom / $heatmap_zoom_step}]
    }

    # Clamp to limits
    if {$new_zoom < $heatmap_min_zoom} { set new_zoom $heatmap_min_zoom }
    if {$new_zoom > $heatmap_max_zoom} { set new_zoom $heatmap_max_zoom }

    if {$new_zoom != $heatmap_zoom} {
        # Get canvas coordinates before zoom
        set canvas_x [$heatmap_canvas canvasx $x]
        set canvas_y [$heatmap_canvas canvasy $y]

        # Save old zoom before assignment
        set old_zoom $heatmap_zoom
        set heatmap_zoom $new_zoom
        update_heatmap_zoom_display
        draw_heatmap

        # Use old_zoom for scroll position calculation
        set scale_factor [expr {$new_zoom / $old_zoom}]

        # Adjust scroll to keep point under cursor
        set new_canvas_x [expr {$canvas_x * $scale_factor}]
        set new_canvas_y [expr {$canvas_y * $scale_factor}]
        set scroll_region [$heatmap_canvas cget -scrollregion]
        if {[llength $scroll_region] == 4} {
            lassign $scroll_region sr_x1 sr_y1 sr_x2 sr_y2
            set sr_width [expr {$sr_x2 - $sr_x1}]
            set sr_height [expr {$sr_y2 - $sr_y1}]
            if {$sr_width > 0 && $sr_height > 0} {
                set frac_x [expr {($new_canvas_x - $x) / double($sr_width)}]
                set frac_y [expr {($new_canvas_y - $y) / double($sr_height)}]
                $heatmap_canvas xview moveto [expr {max(0.0, $frac_x)}]
                $heatmap_canvas yview moveto [expr {max(0.0, $frac_y)}]
            }
        }
    }
}

proc ::Interactions::Tabs::on_heatmap_pan_start {x y} {
    variable heatmap_pan_x
    variable heatmap_pan_y
    set heatmap_pan_x $x
    set heatmap_pan_y $y
}

proc ::Interactions::Tabs::on_heatmap_pan_move {x y} {
    variable heatmap_canvas
    variable heatmap_pan_x
    variable heatmap_pan_y

    set dx [expr {$heatmap_pan_x - $x}]
    set dy [expr {$heatmap_pan_y - $y}]

    $heatmap_canvas xview scroll $dx units
    $heatmap_canvas yview scroll $dy units

    set heatmap_pan_x $x
    set heatmap_pan_y $y
}

################################################################################
# Region Selection for Zoom
################################################################################

proc ::Interactions::Tabs::heatmap_toggle_selection_mode {} {
    variable heatmap_selection_mode
    variable heatmap_canvas

    set heatmap_selection_mode [expr {!$heatmap_selection_mode}]

    if {$heatmap_selection_mode} {
        $heatmap_canvas configure -cursor crosshair
    } else {
        $heatmap_canvas configure -cursor {}
        # Remove any existing selection rectangle
        $heatmap_canvas delete selection_rect
    }
}

proc ::Interactions::Tabs::on_heatmap_select_start {x y} {
    variable heatmap_selection_mode
    variable heatmap_canvas
    variable heatmap_sel_start_x
    variable heatmap_sel_start_y
    variable heatmap_sel_rect

    if {!$heatmap_selection_mode} {
        return
    }

    # Convert to canvas coordinates
    set heatmap_sel_start_x [$heatmap_canvas canvasx $x]
    set heatmap_sel_start_y [$heatmap_canvas canvasy $y]

    # Remove any existing selection rectangle
    $heatmap_canvas delete selection_rect

    # Create new selection rectangle
    set heatmap_sel_rect [$heatmap_canvas create rectangle \
        $heatmap_sel_start_x $heatmap_sel_start_y \
        $heatmap_sel_start_x $heatmap_sel_start_y \
        -outline "#0078D7" -width 2 -dash {4 4} \
        -tags selection_rect]
}

proc ::Interactions::Tabs::on_heatmap_select_drag {x y} {
    variable heatmap_selection_mode
    variable heatmap_canvas
    variable heatmap_sel_start_x
    variable heatmap_sel_start_y
    variable heatmap_sel_rect

    if {!$heatmap_selection_mode || $heatmap_sel_rect eq ""} {
        return
    }

    # Convert to canvas coordinates
    set cur_x [$heatmap_canvas canvasx $x]
    set cur_y [$heatmap_canvas canvasy $y]

    # Update rectangle
    $heatmap_canvas coords $heatmap_sel_rect \
        $heatmap_sel_start_x $heatmap_sel_start_y $cur_x $cur_y
}

proc ::Interactions::Tabs::on_heatmap_select_end {x y} {
    variable heatmap_selection_mode
    variable heatmap_canvas
    variable heatmap_sel_start_x
    variable heatmap_sel_start_y
    variable heatmap_sel_rect
    variable heatmap_zoom

    if {!$heatmap_selection_mode || $heatmap_sel_rect eq ""} {
        return
    }

    # Get final coordinates
    set end_x [$heatmap_canvas canvasx $x]
    set end_y [$heatmap_canvas canvasy $y]

    # Calculate selection bounds
    set x1 [expr {min($heatmap_sel_start_x, $end_x)}]
    set y1 [expr {min($heatmap_sel_start_y, $end_y)}]
    set x2 [expr {max($heatmap_sel_start_x, $end_x)}]
    set y2 [expr {max($heatmap_sel_start_y, $end_y)}]

    set sel_width [expr {$x2 - $x1}]
    set sel_height [expr {$y2 - $y1}]

    # Only zoom if selection is meaningful (> 10 pixels)
    if {$sel_width > 10 && $sel_height > 10} {
        # Get current scroll region to calculate relative position
        set old_scroll_region [$heatmap_canvas cget -scrollregion]
        if {[llength $old_scroll_region] != 4} {
            $heatmap_canvas delete selection_rect
            set heatmap_sel_rect ""
            set heatmap_selection_mode 0
            return
        }

        lassign $old_scroll_region old_sr_x1 old_sr_y1 old_sr_x2 old_sr_y2
        set old_sr_width [expr {$old_sr_x2 - $old_sr_x1}]
        set old_sr_height [expr {$old_sr_y2 - $old_sr_y1}]

        # Calculate center of selection as fraction of total content
        set center_x [expr {($x1 + $x2) / 2.0}]
        set center_y [expr {($y1 + $y2) / 2.0}]
        set frac_x [expr {$center_x / $old_sr_width}]
        set frac_y [expr {$center_y / $old_sr_height}]

        # Get canvas visible dimensions
        set canvas_width [winfo width $heatmap_canvas]
        set canvas_height [winfo height $heatmap_canvas]

        # Calculate zoom factor to fit selection
        set zoom_x [expr {double($canvas_width) / $sel_width}]
        set zoom_y [expr {double($canvas_height) / $sel_height}]
        set new_zoom [expr {$heatmap_zoom * min($zoom_x, $zoom_y) * 0.9}]  ;# 0.9 for margin

        # Clamp zoom
        variable heatmap_max_zoom
        if {$new_zoom > $heatmap_max_zoom} {
            set new_zoom $heatmap_max_zoom
        }

        # Set new zoom and redraw
        set heatmap_zoom $new_zoom
        update_heatmap_zoom_display
        draw_heatmap

        # Schedule scroll to center after redraw completes
        after 50 [list ::Interactions::Tabs::heatmap_scroll_to_fraction $frac_x $frac_y]
    }

    # Remove selection rectangle and exit selection mode
    $heatmap_canvas delete selection_rect
    set heatmap_sel_rect ""
    set heatmap_selection_mode 0
    $heatmap_canvas configure -cursor crosshair
}

proc ::Interactions::Tabs::heatmap_scroll_to_fraction {frac_x frac_y} {
    variable heatmap_canvas

    # Get current (new) scroll region
    set scroll_region [$heatmap_canvas cget -scrollregion]
    if {[llength $scroll_region] != 4} return

    lassign $scroll_region sr_x1 sr_y1 sr_x2 sr_y2
    set sr_width [expr {$sr_x2 - $sr_x1}]
    set sr_height [expr {$sr_y2 - $sr_y1}]

    if {$sr_width <= 0 || $sr_height <= 0} return

    # Get canvas visible dimensions
    set canvas_width [winfo width $heatmap_canvas]
    set canvas_height [winfo height $heatmap_canvas]

    # Calculate the fraction of visible area
    set visible_frac_x [expr {double($canvas_width) / $sr_width}]
    set visible_frac_y [expr {double($canvas_height) / $sr_height}]

    # Calculate scroll position to center the target fraction
    # We want frac_x to be at the center of the visible area
    set scroll_x [expr {$frac_x - ($visible_frac_x / 2.0)}]
    set scroll_y [expr {$frac_y - ($visible_frac_y / 2.0)}]

    # Clamp to valid range [0, 1-visible_frac]
    set scroll_x [expr {max(0.0, min(1.0 - $visible_frac_x, $scroll_x))}]
    set scroll_y [expr {max(0.0, min(1.0 - $visible_frac_y, $scroll_y))}]

    $heatmap_canvas xview moveto $scroll_x
    $heatmap_canvas yview moveto $scroll_y
}

################################################################################
# Tooltip
################################################################################

proc ::Interactions::Tabs::on_heatmap_motion {x y} {
    variable heatmap_canvas

    # Find item under cursor
    set item [$heatmap_canvas find withtag current]
    if {$item eq ""} {
        hide_heatmap_tooltip
        return
    }

    set tags [$heatmap_canvas gettags $item]

    # Check if it's a cell
    foreach tag $tags {
        if {[string match "cell_*" $tag]} {
            regexp {cell_(\d+)_(\d+)} $tag -> row col
            show_heatmap_tooltip $x $y $row $col
            return
        }
    }

    hide_heatmap_tooltip
}

proc ::Interactions::Tabs::show_heatmap_tooltip {x y row col} {
    variable heatmap_canvas
    variable heatmap_display_data
    variable heatmap_display_resinfo_a
    variable heatmap_display_resinfo_b

    # Use the currently displayed (possibly filtered) data
    if {$row < 0 || $row >= [llength $heatmap_display_resinfo_a]} return
    if {$col < 0 || $col >= [llength $heatmap_display_resinfo_b]} return

    set resA [lindex $heatmap_display_resinfo_a $row]
    set resB [lindex $heatmap_display_resinfo_b $col]
    set value [lindex [lindex $heatmap_display_data $row] $col]

    set text "$resA - $resB\nPersistence: [format %.1f $value]%"

    # Position tooltip
    set canvas_x [expr {[winfo rootx $heatmap_canvas] + $x + 15}]
    set canvas_y [expr {[winfo rooty $heatmap_canvas] + $y + 15}]

    # Create or update tooltip window
    set tip .heatmap_tooltip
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

proc ::Interactions::Tabs::hide_heatmap_tooltip {} {
    set tip .heatmap_tooltip
    if {[winfo exists $tip]} {
        wm withdraw $tip
    }
}

################################################################################
# Event Handlers
################################################################################

proc ::Interactions::Tabs::on_heatmap_resize {width height} {
    after cancel [namespace code draw_heatmap]
    after 150 [namespace code draw_heatmap]
}

################################################################################
# Placeholder
################################################################################

proc ::Interactions::Tabs::show_heatmap_placeholder {} {
    variable heatmap_canvas

    if {$heatmap_canvas eq "" || ![winfo exists $heatmap_canvas]} {
        return
    }

    $heatmap_canvas delete all
    set width [winfo width $heatmap_canvas]
    set height [winfo height $heatmap_canvas]

    $heatmap_canvas create text [expr {$width / 2}] [expr {$height / 2}] \
        -text "No heatmap data.\nRun trajectory analysis to see results." \
        -font BodyFont -fill gray -justify center -tags placeholder
}

proc ::Interactions::Tabs::hide_heatmap_placeholder {} {
    variable heatmap_canvas

    if {$heatmap_canvas ne "" && [winfo exists $heatmap_canvas]} {
        $heatmap_canvas delete placeholder
    }
}

################################################################################
# Canvas Accessor
################################################################################

proc ::Interactions::Tabs::get_heatmap_canvas {} {
    variable heatmap_canvas
    return $heatmap_canvas
}

puts "Interactions::Tabs::Heatmap module loaded"
