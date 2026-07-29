################################################################################
# CSV Export Module
################################################################################

namespace eval ::RMSDTK::Export::CSV {

    # Get format string for CSV values based on config
    proc get_format {} {
        set decimals [::RMSDTK::Config::get csvDecimalPlaces]
        return "%.${decimals}f"
    }

    # Export multi-molecule RMSD data to CSV (wide format)
    proc export_multi_rmsd {filename} {
        set data [::RMSDTK::Data::retrieve multi_rmsd]

        if {$data eq "" || [dict size $data] == 0} {
            error "No multi-molecule RMSD data available"
        }

        set fp [open $filename w]
        set fmt [get_format]

        try {
            # Build header with molecule names
            set header "Frame"
            set mol_list {}
            dict for {molid mol_data} $data {
                if {[dict exists $mol_data error]} continue
                set name [dict get $mol_data name]
                # Sanitize name for CSV
                regsub -all {[,\"]} $name "_" name
                append header ",mol${molid}_${name}"
                lappend mol_list $molid
            }
            puts $fp $header

            # Find the maximum number of frames
            set max_frames 0
            foreach molid $mol_list {
                set mol_data [dict get $data $molid]
                set frames [dict get $mol_data frames]
                if {[llength $frames] > $max_frames} {
                    set max_frames [llength $frames]
                }
            }

            # Write data rows
            for {set i 0} {$i < $max_frames} {incr i} {
                set row $i
                foreach molid $mol_list {
                    set mol_data [dict get $data $molid]
                    set values [dict get $mol_data values]
                    if {$i < [llength $values]} {
                        append row ",[format $fmt [lindex $values $i]]"
                    } else {
                        append row ","
                    }
                }
                puts $fp $row
            }

            puts "Multi-molecule RMSD data exported to: $filename"

        } finally {
            catch {close $fp}
        }
    }

    # Export multi-molecule RMSD data to CSV (long/tidy format) - kept for potential future use
    proc export_multi_rmsd_long {filename} {
        set data [::RMSDTK::Data::retrieve multi_rmsd]

        if {$data eq "" || [dict size $data] == 0} {
            error "No multi-molecule RMSD data available"
        }

        set fp [open $filename w]
        set fmt [get_format]

        try {
            # Header for long format
            puts $fp "Frame,MolID,MolName,RMSD"

            # Write data for each molecule
            dict for {molid mol_data} $data {
                if {[dict exists $mol_data error]} continue

                set name [dict get $mol_data name]
                regsub -all {[,\"]} $name "_" name
                set frames [dict get $mol_data frames]
                set values [dict get $mol_data values]

                foreach frame $frames value $values {
                    puts $fp "$frame,$molid,\"$name\",[format $fmt $value]"
                }
            }

            puts "Multi-molecule RMSD data exported (long format) to: $filename"

        } finally {
            catch {close $fp}
        }
    }

    # Export multi-molecule RMSF data to CSV (wide format)
    proc export_multi_rmsf {filename} {
        set data [::RMSDTK::Data::retrieve multi_rmsf]

        if {$data eq "" || [dict size $data] == 0} {
            error "No multi-molecule RMSF data available"
        }

        set fp [open $filename w]
        set fmt [get_format]

        try {
            # Build header with molecule names
            set header "Residue"
            set mol_list {}
            dict for {molid mol_data} $data {
                if {[dict exists $mol_data error]} continue
                set name [dict get $mol_data name]
                regsub -all {[,\"]} $name "_" name
                append header ",mol${molid}_${name}"
                lappend mol_list $molid
            }
            puts $fp $header

            # Find the maximum number of residues (use first molecule as reference)
            set first_mol [lindex $mol_list 0]
            set ref_residues [dict get [dict get $data $first_mol] residues]

            # Write data rows
            foreach res $ref_residues {
                set row $res
                foreach molid $mol_list {
                    set mol_data [dict get $data $molid]
                    set residues [dict get $mol_data residues]
                    set values [dict get $mol_data values]

                    # Find index of this residue
                    set idx [lsearch -exact $residues $res]
                    if {$idx >= 0 && $idx < [llength $values]} {
                        append row ",[format $fmt [lindex $values $idx]]"
                    } else {
                        append row ","
                    }
                }
                puts $fp $row
            }

            puts "Multi-molecule RMSF data exported to: $filename"

        } finally {
            catch {close $fp}
        }
    }

    # Export multi-molecule RMSF data to CSV (long/tidy format) - kept for potential future use
    proc export_multi_rmsf_long {filename} {
        set data [::RMSDTK::Data::retrieve multi_rmsf]

        if {$data eq "" || [dict size $data] == 0} {
            error "No multi-molecule RMSF data available"
        }

        set fp [open $filename w]
        set fmt [get_format]

        try {
            # Header for long format
            puts $fp "Residue,MolID,MolName,RMSF"

            # Write data for each molecule
            dict for {molid mol_data} $data {
                if {[dict exists $mol_data error]} continue

                set name [dict get $mol_data name]
                regsub -all {[,\"]} $name "_" name
                set residues [dict get $mol_data residues]
                set values [dict get $mol_data values]

                foreach res $residues value $values {
                    puts $fp "$res,$molid,\"$name\",[format $fmt $value]"
                }
            }

            puts "Multi-molecule RMSF data exported (long format) to: $filename"

        } finally {
            catch {close $fp}
        }
    }

    proc export_rmsd {filename} {
        set data [::RMSDTK::Data::retrieve rmsd]

        if {[llength $data] == 0} {
            error "No RMSD data available"
        }

        set fp [open $filename w]
        set fmt [get_format]

        # Use try/finally to ensure file handle is always closed
        try {
            puts $fp "Frame,RMSD (Angstrom)"

            set frame 0
            foreach value $data {
                puts $fp "$frame,[format $fmt $value]"
                incr frame
            }

            puts "RMSD data exported to: $filename"
        } finally {
            # Always close file handle to prevent resource leaks
            catch {close $fp}
        }
    }
    
    proc export_rmsf {filename} {
        set data [::RMSDTK::Data::retrieve rmsf]
        set residues [::RMSDTK::Data::retrieve residues]

        if {[llength $data] == 0} {
            error "No RMSF data available"
        }

        # If residue list is not available, fall back to indices
        if {[llength $residues] == 0} {
            set residues [list]
            for {set i 0} {$i < [llength $data]} {incr i} {
                lappend residues $i
            }
        }

        set fp [open $filename w]
        set fmt [get_format]

        # Use try/finally to ensure file handle is always closed
        try {
            puts $fp "Residue,RMSF (Angstrom)"

            # Use actual residue numbers instead of indices
            foreach residue $residues value $data {
                puts $fp "$residue,[format $fmt $value]"
            }

            puts "RMSF data exported to: $filename"
        } finally {
            # Always close file handle to prevent resource leaks
            catch {close $fp}
        }
    }
    
    proc export_wrmsd {filename} {
        set data [::RMSDTK::Data::retrieve wrmsd]
        set windows [::RMSDTK::Data::retrieve wrmsd_windows]
        set residues [::RMSDTK::Data::retrieve residues]

        if {[llength $data] == 0} {
            error "No wRMSD data available"
        }

        set fp [open $filename w]
        set fmt [get_format]

        # Use try/finally to ensure file handle is always closed
        try {
            # Header
            set header "Residue"
            foreach window $windows {
                append header ",$window"
            }
            puts $fp $header

            # Data matrix - use actual residue numbers
            for {set r 0} {$r < [llength $residues]} {incr r} {
                set residueNum [lindex $residues $r]
                set row "$residueNum"
                foreach windowData $data {
                    append row ",[format $fmt [lindex $windowData $r]]"
                }
                puts $fp $row
            }

            puts "wRMSD data exported to: $filename"
        } finally {
            # Always close file handle to prevent resource leaks
            catch {close $fp}
        }
    }
    
    proc export_heatmap {filename} {
        set data [::RMSDTK::Data::retrieve heatmap_data]
        set windows [::RMSDTK::Data::retrieve heatmap_windows]
        set residues [::RMSDTK::Data::retrieve residues]

        if {[llength $data] == 0} {
            error "No heatmap data available"
        }

        set fp [open $filename w]
        set fmt [get_format]

        # Use try/finally to ensure file handle is always closed
        try {
            # Header
            set header "Window"
            foreach res $residues {
                append header ",Residue_$res"
            }
            puts $fp $header

            # Data rows
            set w 0
            foreach windowData $data {
                set windowLabel [lindex $windows $w]
                regsub -all {[,\"]} $windowLabel "_" windowLabel
                set row "\"$windowLabel\""
                foreach value $windowData {
                    append row ",[format $fmt $value]"
                }
                puts $fp $row
                incr w
            }

            puts "Heatmap data exported to: $filename"
        } finally {
            # Always close file handle to prevent resource leaks
            catch {close $fp}
        }
    }
}
