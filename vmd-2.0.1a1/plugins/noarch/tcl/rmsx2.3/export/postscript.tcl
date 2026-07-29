################################################################################
# PostScript Export Module
################################################################################

namespace eval ::RMSDTK::Export::PostScript {
    proc export_plot {type filename} {
        if {[::RMSDTK::Plots::export_postscript $type $filename] == 0} {
            puts "PostScript exported: $filename"
            return 1
        }
        return 0
    }
    
    proc export_canvas {canvas filename} {
        update idletasks
        set bbox [$canvas bbox all]
        
        if {[llength $bbox] == 0} {
            error "Nothing to export from canvas"
        }
        
        $canvas postscript -file $filename \
            -x [lindex $bbox 0] -y [lindex $bbox 1] \
            -width [expr [lindex $bbox 2] - [lindex $bbox 0]] \
            -height [expr [lindex $bbox 3] - [lindex $bbox 1]]
        
        puts "Canvas exported to PostScript: $filename"
        return 1
    }
}
