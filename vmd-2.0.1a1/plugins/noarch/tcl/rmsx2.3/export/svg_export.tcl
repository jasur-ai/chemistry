################################################################################
# SVG Export Module - Pure Tcl canvas to SVG conversion
# Exports Tk canvas content to scalable vector graphics format
################################################################################

namespace eval ::RMSDTK::Export::SVG {

    # Main entry point: export a canvas to SVG file
    proc export_canvas {canvas filename} {
        if {$canvas eq "" || ![winfo exists $canvas]} {
            error "Invalid canvas widget"
        }

        update idletasks

        # Get canvas bounds
        set bbox [$canvas bbox all]
        if {$bbox eq ""} {
            # Empty canvas - use default size
            set bbox [list 0 0 400 300]
        }

        lassign $bbox x1 y1 x2 y2

        # Add margin
        set margin 10
        set x1 [expr {$x1 - $margin}]
        set y1 [expr {$y1 - $margin}]
        set x2 [expr {$x2 + $margin}]
        set y2 [expr {$y2 + $margin}]

        set width [expr {$x2 - $x1}]
        set height [expr {$y2 - $y1}]

        # Build SVG content
        set svg [svg_header $width $height $x1 $y1]

        # Add white background
        append svg [svg_rect $x1 $y1 $width $height "white" "" 0]

        # Export all canvas items in display order
        foreach item [$canvas find all] {
            append svg [item_to_svg $canvas $item]
        }

        append svg "</svg>\n"

        # Write to file
        set f [open $filename w]
        fconfigure $f -encoding utf-8
        puts -nonewline $f $svg
        close $f

        puts "SVG exported: $filename"
        return 1
    }

    # Generate SVG header
    proc svg_header {width height viewbox_x viewbox_y} {
        set header "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        append header "<svg xmlns=\"http://www.w3.org/2000/svg\"\n"
        append header "     xmlns:xlink=\"http://www.w3.org/1999/xlink\"\n"
        append header "     width=\"${width}\" height=\"${height}\"\n"
        append header "     viewBox=\"$viewbox_x $viewbox_y $width $height\">\n"
        return $header
    }

    # Convert a single canvas item to SVG
    proc item_to_svg {canvas item} {
        set type [$canvas type $item]

        switch $type {
            "line"      { return [line_to_svg $canvas $item] }
            "rectangle" { return [rectangle_to_svg $canvas $item] }
            "oval"      { return [oval_to_svg $canvas $item] }
            "polygon"   { return [polygon_to_svg $canvas $item] }
            "text"      { return [text_to_svg $canvas $item] }
            "arc"       { return [arc_to_svg $canvas $item] }
            "image"     { return [image_to_svg $canvas $item] }
            "window"    { return "" }  ;# Can't export embedded windows
            "bitmap"    { return "" }  ;# Skip bitmaps for now
            default     { return "" }
        }
    }

    # Convert line item to SVG
    proc line_to_svg {canvas item} {
        set coords [$canvas coords $item]

        # Get properties
        set fill [get_color $canvas $item -fill]
        set width [get_safe_option $canvas $item -width 1]
        set dash [get_safe_option $canvas $item -dash ""]
        set arrow [get_safe_option $canvas $item -arrow "none"]
        set smooth [get_safe_option $canvas $item -smooth 0]
        set capstyle [get_safe_option $canvas $item -capstyle "butt"]
        set joinstyle [get_safe_option $canvas $item -joinstyle "miter"]

        if {$fill eq ""} {
            set fill "black"
        }

        # Build style attributes
        set style "stroke=\"$fill\" stroke-width=\"$width\" fill=\"none\""
        append style " stroke-linecap=\"[cap_to_svg $capstyle]\""
        append style " stroke-linejoin=\"[join_to_svg $joinstyle]\""

        if {$dash ne ""} {
            append style " stroke-dasharray=\"[dash_to_svg $dash]\""
        }

        # Simple line (2 points)
        if {[llength $coords] == 4} {
            lassign $coords x1 y1 x2 y2
            return "  <line x1=\"$x1\" y1=\"$y1\" x2=\"$x2\" y2=\"$y2\" $style/>\n"
        }

        # Polyline (multiple points)
        if {$smooth && [llength $coords] >= 6} {
            # Convert to bezier path
            return [smooth_line_to_svg $coords $style]
        } else {
            # Regular polyline
            set points ""
            foreach {x y} $coords {
                append points "$x,$y "
            }
            return "  <polyline points=\"[string trim $points]\" $style/>\n"
        }
    }

    # Convert smooth line to SVG bezier path
    proc smooth_line_to_svg {coords style} {
        # Use Catmull-Rom to Bezier conversion
        set path "M [lindex $coords 0],[lindex $coords 1] "

        set n [expr {[llength $coords] / 2}]
        for {set i 0} {$i < $n - 1} {incr i} {
            set x0 [lindex $coords [expr {$i * 2}]]
            set y0 [lindex $coords [expr {$i * 2 + 1}]]
            set x1 [lindex $coords [expr {($i + 1) * 2}]]
            set y1 [lindex $coords [expr {($i + 1) * 2 + 1}]]

            # Simple line segment for now (full Catmull-Rom is complex)
            append path "L $x1,$y1 "
        }

        return "  <path d=\"$path\" $style/>\n"
    }

    # Convert rectangle item to SVG
    proc rectangle_to_svg {canvas item} {
        set coords [$canvas coords $item]
        lassign $coords x1 y1 x2 y2

        set width [expr {$x2 - $x1}]
        set height [expr {$y2 - $y1}]

        set fill [get_color $canvas $item -fill]
        set outline [get_color $canvas $item -outline]
        set stroke_width [get_safe_option $canvas $item -width 1]

        return [svg_rect $x1 $y1 $width $height $fill $outline $stroke_width]
    }

    # Helper to generate SVG rect element
    proc svg_rect {x y width height fill outline stroke_width} {
        set svg "  <rect x=\"$x\" y=\"$y\" width=\"$width\" height=\"$height\""

        if {$fill ne ""} {
            append svg " fill=\"$fill\""
        } else {
            append svg " fill=\"none\""
        }

        if {$outline ne ""} {
            append svg " stroke=\"$outline\" stroke-width=\"$stroke_width\""
        }

        append svg "/>\n"
        return $svg
    }

    # Convert oval item to SVG
    proc oval_to_svg {canvas item} {
        set coords [$canvas coords $item]
        lassign $coords x1 y1 x2 y2

        set cx [expr {($x1 + $x2) / 2.0}]
        set cy [expr {($y1 + $y2) / 2.0}]
        set rx [expr {abs($x2 - $x1) / 2.0}]
        set ry [expr {abs($y2 - $y1) / 2.0}]

        set fill [get_color $canvas $item -fill]
        set outline [get_color $canvas $item -outline]
        set stroke_width [get_safe_option $canvas $item -width 1]

        set svg "  <ellipse cx=\"$cx\" cy=\"$cy\" rx=\"$rx\" ry=\"$ry\""

        if {$fill ne ""} {
            append svg " fill=\"$fill\""
        } else {
            append svg " fill=\"none\""
        }

        if {$outline ne ""} {
            append svg " stroke=\"$outline\" stroke-width=\"$stroke_width\""
        }

        append svg "/>\n"
        return $svg
    }

    # Convert polygon item to SVG
    proc polygon_to_svg {canvas item} {
        set coords [$canvas coords $item]

        set fill [get_color $canvas $item -fill]
        set outline [get_color $canvas $item -outline]
        set stroke_width [get_safe_option $canvas $item -width 1]

        set points ""
        foreach {x y} $coords {
            append points "$x,$y "
        }

        set svg "  <polygon points=\"[string trim $points]\""

        if {$fill ne ""} {
            append svg " fill=\"$fill\""
        } else {
            append svg " fill=\"none\""
        }

        if {$outline ne ""} {
            append svg " stroke=\"$outline\" stroke-width=\"$stroke_width\""
        }

        append svg "/>\n"
        return $svg
    }

    # Convert text item to SVG
    proc text_to_svg {canvas item} {
        set coords [$canvas coords $item]
        lassign $coords x y

        set text [$canvas itemcget $item -text]
        set fill [get_color $canvas $item -fill]
        set anchor [get_safe_option $canvas $item -anchor "center"]
        set font [get_safe_option $canvas $item -font "TkDefaultFont"]
        set angle [get_safe_option $canvas $item -angle 0]

        if {$fill eq ""} {
            set fill "black"
        }

        # Parse font
        lassign [parse_font $font] font_family font_size font_weight font_style

        # Map anchor to SVG text-anchor and dominant-baseline
        lassign [anchor_to_svg $anchor] text_anchor dominant_baseline

        # Escape special XML characters
        set text [escape_xml $text]

        set svg "  <text x=\"$x\" y=\"$y\""
        append svg " fill=\"$fill\""
        append svg " font-family=\"$font_family\""
        append svg " font-size=\"${font_size}px\""

        if {$font_weight ne "normal"} {
            append svg " font-weight=\"$font_weight\""
        }
        if {$font_style ne "normal"} {
            append svg " font-style=\"$font_style\""
        }

        append svg " text-anchor=\"$text_anchor\""
        append svg " dominant-baseline=\"$dominant_baseline\""

        if {$angle != 0} {
            append svg " transform=\"rotate($angle $x $y)\""
        }

        append svg ">$text</text>\n"
        return $svg
    }

    # Convert arc item to SVG path
    proc arc_to_svg {canvas item} {
        set coords [$canvas coords $item]
        lassign $coords x1 y1 x2 y2

        set start [get_safe_option $canvas $item -start 0]
        set extent [get_safe_option $canvas $item -extent 90]
        set style_type [get_safe_option $canvas $item -style "pieslice"]

        set fill [get_color $canvas $item -fill]
        set outline [get_color $canvas $item -outline]
        set stroke_width [get_safe_option $canvas $item -width 1]

        # Calculate ellipse parameters
        set cx [expr {($x1 + $x2) / 2.0}]
        set cy [expr {($y1 + $y2) / 2.0}]
        set rx [expr {abs($x2 - $x1) / 2.0}]
        set ry [expr {abs($y2 - $y1) / 2.0}]

        # Convert angles (Tk uses degrees, counter-clockwise from 3 o'clock)
        # SVG uses radians, clockwise from 3 o'clock
        set start_rad [expr {-$start * 3.14159265359 / 180.0}]
        set end_rad [expr {-($start + $extent) * 3.14159265359 / 180.0}]

        set x_start [expr {$cx + $rx * cos($start_rad)}]
        set y_start [expr {$cy + $ry * sin($start_rad)}]
        set x_end [expr {$cx + $rx * cos($end_rad)}]
        set y_end [expr {$cy + $ry * sin($end_rad)}]

        set large_arc [expr {abs($extent) > 180 ? 1 : 0}]
        set sweep [expr {$extent > 0 ? 0 : 1}]

        # Build path based on style
        switch $style_type {
            "arc" {
                set path "M $x_start,$y_start A $rx,$ry 0 $large_arc,$sweep $x_end,$y_end"
            }
            "chord" {
                set path "M $x_start,$y_start A $rx,$ry 0 $large_arc,$sweep $x_end,$y_end Z"
            }
            "pieslice" {
                set path "M $cx,$cy L $x_start,$y_start A $rx,$ry 0 $large_arc,$sweep $x_end,$y_end Z"
            }
            default {
                set path "M $x_start,$y_start A $rx,$ry 0 $large_arc,$sweep $x_end,$y_end"
            }
        }

        set svg "  <path d=\"$path\""

        if {$fill ne "" && $style_type ne "arc"} {
            append svg " fill=\"$fill\""
        } else {
            append svg " fill=\"none\""
        }

        if {$outline ne ""} {
            append svg " stroke=\"$outline\" stroke-width=\"$stroke_width\""
        }

        append svg "/>\n"
        return $svg
    }

    # Convert image item to SVG (embedded as base64)
    proc image_to_svg {canvas item} {
        set coords [$canvas coords $item]
        lassign $coords x y

        set image_name [get_safe_option $canvas $item -image ""]
        if {$image_name eq ""} {
            return ""
        }

        # Check if image exists
        if {[catch {image width $image_name} width]} {
            return ""
        }
        set height [image height $image_name]

        # Get anchor and adjust position
        set anchor [get_safe_option $canvas $item -anchor "center"]
        lassign [adjust_image_position $x $y $width $height $anchor] x y

        # Get temp directory - compatible with older Tcl versions
        set tempdir ""
        if {[catch {set tempdir [file tempdir]}]} {
            # Fallback for older Tcl versions
            if {[info exists ::env(TMPDIR)]} {
                set tempdir $::env(TMPDIR)
            } elseif {[info exists ::env(TMP)]} {
                set tempdir $::env(TMP)
            } elseif {[info exists ::env(TEMP)]} {
                set tempdir $::env(TEMP)
            } elseif {$::tcl_platform(platform) eq "unix"} {
                set tempdir "/tmp"
            } else {
                set tempdir "."
            }
        }

        # Try PNG first (requires Img package), then GIF (built-in), then PPM (fallback)
        # Use lowercase format names for compatibility
        set base64 ""
        set format_used ""

        # Try PNG format first (best quality, requires Img package)
        set tempfile [file join $tempdir "rmsx_temp_[pid].png"]
        if {[catch {
            $image_name write $tempfile -format png
            set f [open $tempfile rb]
            set data [read $f]
            close $f
            file delete -force $tempfile
            set base64 [binary encode base64 $data]
            set format_used "png"
            puts "SVG Export: Using PNG format for embedded image"
        } err]} {
            # PNG failed, try GIF format (built-in to Tk, widely supported)
            set tempfile [file join $tempdir "rmsx_temp_[pid].gif"]
            if {[catch {
                $image_name write $tempfile -format gif
                set f [open $tempfile rb]
                set data [read $f]
                close $f
                file delete -force $tempfile
                set base64 [binary encode base64 $data]
                set format_used "gif"
                puts "SVG Export: Using GIF format for embedded image (PNG unavailable)"
            } err2]} {
                # GIF failed, try PPM format (always available but limited browser support)
                set tempfile [file join $tempdir "rmsx_temp_[pid].ppm"]
                if {[catch {
                    $image_name write $tempfile -format ppm
                    set f [open $tempfile rb]
                    set data [read $f]
                    close $f
                    file delete -force $tempfile
                    set base64 [binary encode base64 $data]
                    set format_used "x-portable-pixmap"
                    puts "SVG Export: Using PPM format for embedded image (PNG/GIF unavailable)"
                } err3]} {
                    puts "SVG Export: Failed to export image"
                    puts "  PNG error: $err"
                    puts "  GIF error: $err2"
                    puts "  PPM error: $err3"
                    return ""
                }
            }
        }

        if {$base64 eq ""} {
            return ""
        }

        set svg "  <image x=\"$x\" y=\"$y\" width=\"$width\" height=\"$height\"\n"
        append svg "         xlink:href=\"data:image/$format_used;base64,$base64\"/>\n"
        return $svg
    }

    # Adjust image position based on anchor
    proc adjust_image_position {x y width height anchor} {
        switch $anchor {
            "nw" { }
            "n"  { set x [expr {$x - $width/2.0}] }
            "ne" { set x [expr {$x - $width}] }
            "w"  { set y [expr {$y - $height/2.0}] }
            "center" {
                set x [expr {$x - $width/2.0}]
                set y [expr {$y - $height/2.0}]
            }
            "e"  {
                set x [expr {$x - $width}]
                set y [expr {$y - $height/2.0}]
            }
            "sw" { set y [expr {$y - $height}] }
            "s"  {
                set x [expr {$x - $width/2.0}]
                set y [expr {$y - $height}]
            }
            "se" {
                set x [expr {$x - $width}]
                set y [expr {$y - $height}]
            }
        }
        return [list $x $y]
    }

    #---------------------------------------------------------------------------
    # Helper functions
    #---------------------------------------------------------------------------

    # Safely get canvas item option with default
    proc get_safe_option {canvas item option default} {
        if {[catch {$canvas itemcget $item $option} value]} {
            return $default
        }
        if {$value eq ""} {
            return $default
        }
        return $value
    }

    # Get color, handling special values
    proc get_color {canvas item option} {
        set color [get_safe_option $canvas $item $option ""]

        if {$color eq ""} {
            return ""
        }

        # Handle Tk color names - convert to hex if needed
        if {[catch {winfo rgb $canvas $color} rgb]} {
            return $color
        }

        # Convert 16-bit RGB to hex
        lassign $rgb r g b
        set r [expr {$r / 256}]
        set g [expr {$g / 256}]
        set b [expr {$b / 256}]

        return [format "#%02x%02x%02x" $r $g $b]
    }

    # Parse Tk font specification
    proc parse_font {font} {
        set family "sans-serif"
        set size 12
        set weight "normal"
        set style "normal"

        # Handle different font formats
        if {[llength $font] >= 1} {
            # List format: {family size ?style...?}
            set family [lindex $font 0]

            if {[llength $font] >= 2} {
                set size_val [lindex $font 1]
                if {[string is integer $size_val]} {
                    set size [expr {abs($size_val)}]
                }
            }

            foreach item [lrange $font 2 end] {
                switch -nocase $item {
                    "bold"      { set weight "bold" }
                    "italic"    { set style "italic" }
                    "underline" { }  ;# SVG handles differently
                    "overstrike" { }
                }
            }
        }

        # Map Tk font names to CSS
        switch -glob $family {
            "TkDefaultFont" - "TkTextFont" { set family "sans-serif" }
            "TkFixedFont" - "Courier*" - "Monaco" { set family "monospace" }
            "TkHeadingFont" { set family "sans-serif"; set weight "bold" }
            "Times*" { set family "serif" }
            "Helvetica*" - "Arial*" { set family "sans-serif" }
        }

        return [list $family $size $weight $style]
    }

    # Map Tk anchor to SVG text-anchor and dominant-baseline
    proc anchor_to_svg {anchor} {
        switch $anchor {
            "nw" { return [list "start" "hanging"] }
            "n"  { return [list "middle" "hanging"] }
            "ne" { return [list "end" "hanging"] }
            "w"  { return [list "start" "middle"] }
            "center" - "c" { return [list "middle" "middle"] }
            "e"  { return [list "end" "middle"] }
            "sw" { return [list "start" "alphabetic"] }
            "s"  { return [list "middle" "alphabetic"] }
            "se" { return [list "end" "alphabetic"] }
            default { return [list "middle" "middle"] }
        }
    }

    # Map Tk cap style to SVG
    proc cap_to_svg {capstyle} {
        switch $capstyle {
            "butt"       { return "butt" }
            "projecting" { return "square" }
            "round"      { return "round" }
            default      { return "butt" }
        }
    }

    # Map Tk join style to SVG
    proc join_to_svg {joinstyle} {
        switch $joinstyle {
            "miter" { return "miter" }
            "round" { return "round" }
            "bevel" { return "bevel" }
            default { return "miter" }
        }
    }

    # Convert Tk dash pattern to SVG
    proc dash_to_svg {dash} {
        if {$dash eq ""} {
            return ""
        }

        # Handle named patterns
        switch $dash {
            "."      { return "2,4" }
            "-"      { return "8,4" }
            "-."     { return "8,4,2,4" }
            "-.."    { return "8,4,2,4,2,4" }
            default  {
                # Numeric pattern - join with commas
                return [join $dash ","]
            }
        }
    }

    # Escape XML special characters
    proc escape_xml {text} {
        set text [string map {
            "&" "&amp;"
            "<" "&lt;"
            ">" "&gt;"
            "\"" "&quot;"
            "'" "&apos;"
        } $text]
        return $text
    }

    #---------------------------------------------------------------------------
    # High-level export functions for RMSX plots
    #---------------------------------------------------------------------------

    # Export a multiplot-based plot (RMSD, RMSF, RMSX)
    proc export_plot {type filename} {
        variable ::RMSDTK::Plots::plots

        set plot $::RMSDTK::Plots::plots($type)
        if {$plot eq ""} {
            error "No $type plot available"
        }

        # Get the canvas widget from multiplot
        # multiplot stores the toplevel in the command, canvas is at .f.cf
        set plotWindow ""
        if {[catch {
            # Try to get widget path from multiplot handle
            set plotWindow [$plot getpath]
        } err]} {
            # Fallback: try to find the canvas
            if {[catch {
                # The plot variable might contain the widget path
                set plotWindow [winfo parent [winfo parent $plot]]
            }]} {
                error "Cannot find canvas for $type plot: $err"
            }
        }

        set canvas "$plotWindow.f.cf"
        if {![winfo exists $canvas]} {
            error "Canvas widget not found for $type plot"
        }

        return [export_canvas $canvas $filename]
    }

    # Export heatmap canvas
    proc export_heatmap {filename} {
        set canvas $::RMSDTK::Heatmap::canvas_autofit

        if {$canvas eq "" || ![winfo exists $canvas]} {
            error "No heatmap canvas available"
        }

        return [export_canvas $canvas $filename]
    }

    # Export any active plot by type
    proc export {type filename} {
        switch $type {
            "rmsd" - "rmsf" - "wrmsd" {
                return [export_plot $type $filename]
            }
            "heatmap" {
                return [export_heatmap $filename]
            }
            default {
                error "Unknown plot type: $type"
            }
        }
    }
}
