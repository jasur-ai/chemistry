################################################################################
# Image Export Module
################################################################################

namespace eval ::RMSDTK::Export::Image {
    # Convert a PostScript file to PNG using ImageMagick
    # Tries "magick" (v7+) first, then "convert" (v6)
    # Returns 1 on success, 0 on failure
    proc convert_ps_to_png {psfile pngfile} {
        # Try ImageMagick v7+ ("magick" command)
        if {[catch {exec magick -density 300 -background white -alpha remove -- $psfile $pngfile} err] == 0} {
            puts "Converted PS to PNG using magick (ImageMagick v7+)"
            return 1
        }
        puts "magick attempt: $err"

        # Try ImageMagick v6 ("convert" command)
        if {[catch {exec convert -density 300 -background white -alpha remove -- $psfile $pngfile} err] == 0} {
            puts "Converted PS to PNG using convert (ImageMagick v6)"
            return 1
        }
        puts "convert attempt: $err"

        return 0
    }

    # Export multiplot graph to PNG via PostScript conversion
    proc export_plot_png {type filename} {
        # First export to PostScript
        set psfile "[file rootname $filename].ps"

        if {[::RMSDTK::Export::PostScript::export_plot $type $psfile] == 0} {
            return 0
        }

        # Attempt PS to PNG conversion
        puts "Converting PostScript to PNG using ImageMagick..."

        if {[convert_ps_to_png $psfile $filename]} {
            # Conversion succeeded, delete PS file
            file delete $psfile
            puts "PNG export successful: $filename"
            return 1
        } else {
            # Neither magick nor convert worked
            puts "ImageMagick not found or conversion failed. PostScript saved: $psfile"
            return 2  ;# Partial success - PS saved but PNG conversion failed
        }
    }

    # Export heatmap PNG by capturing the autofit canvas via PostScript → PNG,
    # producing output that matches the on-screen display exactly.
    # Falls back to writing the cached photo image if ImageMagick is unavailable.
    proc export_heatmap_png {filename} {
        set canvas $::RMSDTK::Heatmap::canvas_autofit

        if {$canvas eq "" || ![winfo exists $canvas]} {
            error "No heatmap canvas available"
        }

        update idletasks
        set bbox [$canvas bbox all]
        if {$bbox eq "" || [llength $bbox] == 0} {
            error "Heatmap canvas is empty — run analysis first"
        }

        # Export canvas to a temporary PostScript file, then convert to PNG
        set psfile "[file rootname $filename].ps"

        if {[catch {
            $canvas postscript -file $psfile \
                -x [lindex $bbox 0] -y [lindex $bbox 1] \
                -width [expr {[lindex $bbox 2] - [lindex $bbox 0]}] \
                -height [expr {[lindex $bbox 3] - [lindex $bbox 1]}]
        } err]} {
            error "Failed to generate PostScript from heatmap canvas: $err"
        }

        # Convert PS → PNG using ImageMagick
        if {[convert_ps_to_png $psfile $filename]} {
            file delete $psfile
            puts "Heatmap PNG export successful: $filename"
            return
        }

        # ImageMagick unavailable — fall back to writing the cached photo image
        file delete -force $psfile
        set cached $::RMSDTK::Heatmap::cached_image
        if {$cached ne "" && [lsearch -exact [image names] $cached] >= 0} {
            $cached write $filename -format PNG
            puts "Heatmap PNG saved (from cached image): $filename"
        } else {
            error "PNG conversion requires ImageMagick (magick or convert).\nInstall with: brew install imagemagick"
        }
    }
}
