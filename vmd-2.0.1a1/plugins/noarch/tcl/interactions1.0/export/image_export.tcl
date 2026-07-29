################################################################################
# Image Export Module
# Export visualizations as PNG images
################################################################################

namespace eval ::Interactions::Export::Image {
}

################################################################################
# PNG Export
################################################################################

proc ::Interactions::Export::Image::export_timeline_png {filename} {
    # Get timeline canvas
    set canvas [::Interactions::Tabs::get_timeline_canvas]

    if {$canvas eq "" || ![winfo exists $canvas]} {
        error "Timeline canvas not available"
    }

    export_canvas_to_png $canvas $filename
}

proc ::Interactions::Export::Image::export_heatmap_png {filename} {
    # Get heatmap canvas
    set canvas [::Interactions::Tabs::get_heatmap_canvas]

    if {$canvas eq "" || ![winfo exists $canvas]} {
        error "Heatmap canvas not available"
    }

    export_canvas_to_png $canvas $filename
}

proc ::Interactions::Export::Image::export_canvas_to_png {canvas filename} {
    # First export to PostScript, then convert to PNG

    set ps_file "${filename}.ps"

    # Get canvas dimensions
    set bbox [$canvas bbox all]
    if {$bbox eq ""} {
        # Use canvas size if no items
        set width [winfo width $canvas]
        set height [winfo height $canvas]
        set bbox [list 0 0 $width $height]
    }

    lassign $bbox x1 y1 x2 y2
    set width [expr {$x2 - $x1}]
    set height [expr {$y2 - $y1}]

    # Generate PostScript
    $canvas postscript -file $ps_file -x $x1 -y $y1 \
        -width $width -height $height \
        -colormode color -pageanchor nw

    try {
        # Try to convert with ImageMagick 7 (magick) first, then fall back to convert (ImageMagick 6)
        set converted 0
        if {![catch {exec magick $ps_file -density 150 -quality 95 $filename}]} {
            set converted 1
        } elseif {![catch {exec convert $ps_file -density 150 -quality 95 $filename}]} {
            set converted 1
        }

        if {!$converted} {
            # If ImageMagick fails, try with Ghostscript
            if {[catch {
                exec gs -dSAFER -dBATCH -dNOPAUSE -sDEVICE=png16m \
                    -dGraphicsAlphaBits=4 -dTextAlphaBits=4 \
                    -r150 "-sOutputFile=$filename" $ps_file
            } err2]} {
                # Keep the PostScript file if conversion fails
                puts "Warning: Could not convert to PNG. PostScript saved as: $ps_file"
                puts "Install ImageMagick or Ghostscript for PNG export."
                # Rename .ps file to indicate it's the output
                set ps_final [string map {.png .ps} $filename]
                if {$ps_file ne $ps_final} {
                    file rename -force $ps_file $ps_final
                }
                error "PNG conversion unavailable. Saved as PostScript: $ps_final"
            }
        }
    } finally {
        # Clean up temp .ps file if it still exists
        catch {file delete $ps_file}
    }

    return $filename
}

puts "Interactions::Export::Image module loaded"
