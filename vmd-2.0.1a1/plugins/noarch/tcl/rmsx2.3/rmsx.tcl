#!/usr/bin/env vmd
################################################################################
# RMSD & RMSF Analysis Toolkit for VMD
# Version 2.2 - Unified Modular Architecture
#
# A comprehensive toolkit for molecular dynamics trajectory analysis combining
# RMSD, RMSF, domain analysis, matrix calculations, and advanced visualization.
#
# Main entry point and plugin registration
################################################################################

package require Tk
package require Ttk

package provide rmsx 2.3

namespace eval ::RMSDTK {
    variable version "2.3"
    variable basedir [file dirname [info script]]

    # Load configuration first (required by other modules)
    source [file join $basedir utils config.tcl]

    # Load utilities
    source [file join $basedir utils math.tcl]
    source [file join $basedir utils tooltip.tcl]
    source [file join $basedir utils theme.tcl]
    source [file join $basedir utils icons.tcl]

    # Load core analysis modules
    source [file join $basedir core trajectory.tcl]
    source [file join $basedir core data_manager.tcl]
    source [file join $basedir core analysis.tcl]
    source [file join $basedir core domain_analysis.tcl]
    source [file join $basedir core multi_analysis.tcl]
    source [file join $basedir core validation.tcl]

    # Load visualization modules
    source [file join $basedir visualization colormap.tcl]
    source [file join $basedir visualization plots.tcl]
    source [file join $basedir visualization heatmap.tcl]
    source [file join $basedir visualization structure_color.tcl]

    # Load export modules
    source [file join $basedir export csv_export.tcl]
    source [file join $basedir export image_export.tcl]
    source [file join $basedir export postscript.tcl]
    source [file join $basedir export svg_export.tcl]
    source [file join $basedir export pdb_export.tcl]
    source [file join $basedir export export_manager.tcl]

    # Load GUI modules
    source [file join $basedir gui molecule_table.tcl]
    source [file join $basedir gui input.tcl]
    source [file join $basedir gui controls.tcl]
    source [file join $basedir gui statusbar.tcl]
    source [file join $basedir gui tabs rmsd_tab.tcl]
    source [file join $basedir gui tabs rmsf_tab.tcl]
    source [file join $basedir gui tabs wrmsd_tab.tcl]
    source [file join $basedir gui tabs heatmap_tab.tcl]
    source [file join $basedir gui dialogs comparison.tcl]
    source [file join $basedir gui dialogs statistics.tcl]
    source [file join $basedir gui dialogs export.tcl]
    source [file join $basedir gui dialogs settings.tcl]
    source [file join $basedir gui main_window.tcl]

    # Main entry point - show the GUI
    proc show {} {
        return [::RMSDTK::GUI::create_main_window]
    }
}

# Display usage information
#puts "================================================================================"
#puts " RMSD/RMSF Analysis Toolkit v$::RMSDTK::version"
#puts "================================================================================"
#puts ""
#puts " Usage:"
#puts "   ::RMSDTK::show              - Launch the GUI"
#puts ""
#puts " Package:"
#puts "   package require rmsx        - Load as package"
#puts ""
#puts " Features:"
#puts "   - RMSD/RMSF + Windowed calculations"
#puts "   - Multi-molecule batch analysis (NEW in v2.3)"
#puts "   - Domain-specific analysis"
#puts "   - RMSD matrix analysis"
#puts "   - Structure coloring by RMSF/RMSD"
#puts "   - PDB export with B-factors"
#puts "   - Heatmap visualization"
#puts "   - CSV/PNG/PostScript export"
#puts "   - Multi-molecule comparison plots"
#puts "================================================================================"
