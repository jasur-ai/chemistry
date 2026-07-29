################################################################################
# SVG Export Module
# Export visualizations as SVG vector graphics
################################################################################

namespace eval ::Interactions::Export::SVG {
}

################################################################################
# SVG Export Functions
################################################################################

proc ::Interactions::Export::SVG::export_timeline {filename} {
    set canvas [::Interactions::Tabs::get_timeline_canvas]

    if {$canvas eq "" || ![winfo exists $canvas]} {
        error "Timeline canvas not available"
    }

    export_canvas_to_svg $canvas $filename "Interaction Timeline"
}

proc ::Interactions::Export::SVG::export_heatmap {filename} {
    set canvas [::Interactions::Tabs::get_heatmap_canvas]

    if {$canvas eq "" || ![winfo exists $canvas]} {
        error "Heatmap canvas not available"
    }

    export_canvas_to_svg $canvas $filename "Interaction Heatmap"
}

################################################################################
# Canvas to SVG Conversion
################################################################################

proc ::Interactions::Export::SVG::export_canvas_to_svg {canvas filename title} {
    # Get canvas dimensions
    set width [winfo width $canvas]
    set height [winfo height $canvas]

    # Start SVG document
    set svg "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
    append svg "<svg xmlns=\"http://www.w3.org/2000/svg\" "
    append svg "width=\"$width\" height=\"$height\" "
    append svg "viewBox=\"0 0 $width $height\">\n"

    # Add title (XML-escaped)
    set escaped_title [string map {& &amp; < &lt; > &gt; \" &quot;} $title]
    append svg "  <title>$escaped_title</title>\n"

    # Add white background
    append svg "  <rect width=\"100%\" height=\"100%\" fill=\"white\"/>\n"

    # Process each canvas item
    foreach item [$canvas find all] {
        set type [$canvas type $item]
        set coords [$canvas coords $item]

        switch $type {
            "line" {
                append svg [convert_line $canvas $item $coords]
            }
            "rectangle" {
                append svg [convert_rectangle $canvas $item $coords]
            }
            "oval" {
                append svg [convert_oval $canvas $item $coords]
            }
            "polygon" {
                append svg [convert_polygon $canvas $item $coords]
            }
            "text" {
                append svg [convert_text $canvas $item $coords]
            }
            "arc" {
                append svg [convert_arc $canvas $item $coords]
            }
        }
    }

    append svg "</svg>\n"

    # Write to file
    set fp [open $filename w]
    try {
        puts -nonewline $fp $svg
    } finally {
        close $fp
    }

    return $filename
}

################################################################################
# Item Converters
################################################################################

proc ::Interactions::Export::SVG::convert_line {canvas item coords} {
    set fill [$canvas itemcget $item -fill]
    set width [$canvas itemcget $item -width]
    set smooth [$canvas itemcget $item -smooth]

    if {$fill eq ""} { set fill "black" }
    set fill [color_to_hex $fill]

    if {$smooth eq "1" || $smooth eq "true"} {
        # Convert to path with smooth curves
        return [smooth_line_to_path $coords $fill $width]
    } else {
        # Simple polyline
        set points ""
        foreach {x y} $coords {
            append points "[format %.2f $x],[format %.2f $y] "
        }
        return "  <polyline points=\"$points\" stroke=\"$fill\" stroke-width=\"$width\" fill=\"none\"/>\n"
    }
}

proc ::Interactions::Export::SVG::smooth_line_to_path {coords fill width} {
    if {[llength $coords] < 4} {
        return ""
    }

    set path "M [lindex $coords 0] [lindex $coords 1]"

    for {set i 2} {$i < [llength $coords]} {incr i 2} {
        set x [lindex $coords $i]
        set y [lindex $coords [expr {$i + 1}]]
        append path " L $x $y"
    }

    return "  <path d=\"$path\" stroke=\"$fill\" stroke-width=\"$width\" fill=\"none\"/>\n"
}

proc ::Interactions::Export::SVG::convert_rectangle {canvas item coords} {
    lassign $coords x1 y1 x2 y2

    set fill [$canvas itemcget $item -fill]
    set outline [$canvas itemcget $item -outline]
    set width [$canvas itemcget $item -width]

    set w [expr {$x2 - $x1}]
    set h [expr {$y2 - $y1}]

    set fill_attr ""
    if {$fill ne ""} {
        set fill_attr "fill=\"[color_to_hex $fill]\""
    } else {
        set fill_attr "fill=\"none\""
    }

    set stroke_attr ""
    if {$outline ne ""} {
        set stroke_attr "stroke=\"[color_to_hex $outline]\" stroke-width=\"$width\""
    }

    return "  <rect x=\"$x1\" y=\"$y1\" width=\"$w\" height=\"$h\" $fill_attr $stroke_attr/>\n"
}

proc ::Interactions::Export::SVG::convert_oval {canvas item coords} {
    lassign $coords x1 y1 x2 y2

    set cx [expr {($x1 + $x2) / 2.0}]
    set cy [expr {($y1 + $y2) / 2.0}]
    set rx [expr {($x2 - $x1) / 2.0}]
    set ry [expr {($y2 - $y1) / 2.0}]

    set fill [$canvas itemcget $item -fill]
    set outline [$canvas itemcget $item -outline]

    set fill_attr ""
    if {$fill ne ""} {
        set fill_attr "fill=\"[color_to_hex $fill]\""
    } else {
        set fill_attr "fill=\"none\""
    }

    set stroke_attr ""
    if {$outline ne ""} {
        set stroke_attr "stroke=\"[color_to_hex $outline]\""
    }

    return "  <ellipse cx=\"$cx\" cy=\"$cy\" rx=\"$rx\" ry=\"$ry\" $fill_attr $stroke_attr/>\n"
}

proc ::Interactions::Export::SVG::convert_polygon {canvas item coords} {
    set fill [$canvas itemcget $item -fill]
    set outline [$canvas itemcget $item -outline]

    set points ""
    foreach {x y} $coords {
        append points "[format %.2f $x],[format %.2f $y] "
    }

    set fill_attr ""
    if {$fill ne ""} {
        set fill_attr "fill=\"[color_to_hex $fill]\""
    } else {
        set fill_attr "fill=\"none\""
    }

    set stroke_attr ""
    if {$outline ne ""} {
        set stroke_attr "stroke=\"[color_to_hex $outline]\""
    }

    return "  <polygon points=\"$points\" $fill_attr $stroke_attr/>\n"
}

proc ::Interactions::Export::SVG::convert_text {canvas item coords} {
    lassign $coords x y

    set text [$canvas itemcget $item -text]
    set fill [$canvas itemcget $item -fill]
    set anchor [$canvas itemcget $item -anchor]
    set font [$canvas itemcget $item -font]
    set angle [$canvas itemcget $item -angle]

    if {$fill eq ""} { set fill "black" }
    set fill [color_to_hex $fill]

    # Convert anchor to SVG text-anchor
    set text_anchor "middle"
    set dy "0.35em"
    switch $anchor {
        "n"  { set text_anchor "middle"; set dy "1em" }
        "ne" { set text_anchor "end"; set dy "1em" }
        "e"  { set text_anchor "end"; set dy "0.35em" }
        "se" { set text_anchor "end"; set dy "0em" }
        "s"  { set text_anchor "middle"; set dy "0em" }
        "sw" { set text_anchor "start"; set dy "0em" }
        "w"  { set text_anchor "start"; set dy "0.35em" }
        "nw" { set text_anchor "start"; set dy "1em" }
        "center" { set text_anchor "middle"; set dy "0.35em" }
    }

    # Get font size
    set font_size 12
    catch {
        set font_size [font actual $font -size]
    }

    set transform ""
    if {$angle != 0} {
        set transform "transform=\"rotate($angle $x $y)\""
    }

    # Escape special characters
    set text [string map {& &amp; < &lt; > &gt; \" &quot;} $text]

    return "  <text x=\"$x\" y=\"$y\" fill=\"$fill\" font-size=\"$font_size\" text-anchor=\"$text_anchor\" dy=\"$dy\" $transform>$text</text>\n"
}

proc ::Interactions::Export::SVG::convert_arc {canvas item coords} {
    lassign $coords x1 y1 x2 y2

    set start_deg [$canvas itemcget $item -start]
    set extent_deg [$canvas itemcget $item -extent]
    set style [$canvas itemcget $item -style]
    set fill [$canvas itemcget $item -fill]
    set outline [$canvas itemcget $item -outline]
    set width [$canvas itemcget $item -width]

    # Calculate ellipse center and radii
    set cx [expr {($x1 + $x2) / 2.0}]
    set cy [expr {($y1 + $y2) / 2.0}]
    set rx [expr {($x2 - $x1) / 2.0}]
    set ry [expr {($y2 - $y1) / 2.0}]

    # Convert Tk angles (degrees, counter-clockwise from 3 o'clock)
    # to SVG angles (radians, clockwise from 3 o'clock)
    set pi 3.14159265358979
    set start_rad [expr {-$start_deg * $pi / 180.0}]
    set end_rad [expr {-($start_deg + $extent_deg) * $pi / 180.0}]

    # Arc start and end points
    set sx [expr {$cx + $rx * cos($start_rad)}]
    set sy [expr {$cy + $ry * sin($start_rad)}]
    set ex [expr {$cx + $rx * cos($end_rad)}]
    set ey [expr {$cy + $ry * sin($end_rad)}]

    # Large arc flag: 1 if extent > 180 degrees
    set large_arc [expr {abs($extent_deg) > 180 ? 1 : 0}]
    # Sweep flag: 1 for clockwise (negative extent in Tk = positive in SVG)
    set sweep [expr {$extent_deg < 0 ? 1 : 0}]

    set fill_attr "none"
    set stroke_attr ""

    if {$style eq "arc"} {
        # Arc style: just the arc path, no fill
        if {$outline ne ""} {
            set stroke_attr "stroke=\"[color_to_hex $outline]\" stroke-width=\"$width\""
        }
        set d "M [format %.2f $sx] [format %.2f $sy] A [format %.2f $rx] [format %.2f $ry] 0 $large_arc $sweep [format %.2f $ex] [format %.2f $ey]"
    } elseif {$style eq "pieslice"} {
        # Pie slice: arc + lines to center
        if {$fill ne ""} {
            set fill_attr [color_to_hex $fill]
        }
        if {$outline ne ""} {
            set stroke_attr "stroke=\"[color_to_hex $outline]\" stroke-width=\"$width\""
        }
        set d "M [format %.2f $cx] [format %.2f $cy] L [format %.2f $sx] [format %.2f $sy] A [format %.2f $rx] [format %.2f $ry] 0 $large_arc $sweep [format %.2f $ex] [format %.2f $ey] Z"
    } else {
        # Chord style: arc + straight line between endpoints
        if {$fill ne ""} {
            set fill_attr [color_to_hex $fill]
        }
        if {$outline ne ""} {
            set stroke_attr "stroke=\"[color_to_hex $outline]\" stroke-width=\"$width\""
        }
        set d "M [format %.2f $sx] [format %.2f $sy] A [format %.2f $rx] [format %.2f $ry] 0 $large_arc $sweep [format %.2f $ex] [format %.2f $ey] Z"
    }

    return "  <path d=\"$d\" fill=\"$fill_attr\" $stroke_attr/>\n"
}

################################################################################
# Color Conversion
################################################################################

proc ::Interactions::Export::SVG::color_to_hex {color} {
    # Convert Tk color name to hex
    if {$color eq ""} {
        return "none"
    }

    if {[string index $color 0] eq "#"} {
        return $color
    }

    # Try to get RGB values
    if {[catch {winfo rgb . $color} rgb]} {
        return $color
    }

    lassign $rgb r g b
    # Convert from 16-bit to 8-bit
    set r [expr {$r / 256}]
    set g [expr {$g / 256}]
    set b [expr {$b / 256}]

    return [format "#%02x%02x%02x" $r $g $b]
}

puts "Interactions::Export::SVG module loaded"
