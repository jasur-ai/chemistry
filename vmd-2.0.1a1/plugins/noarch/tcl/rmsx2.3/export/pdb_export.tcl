################################################################################
# PDB Export Module
# Exports PDB files with RMSD/RMSF values in B-factor column
################################################################################

namespace eval ::RMSDTK::PDBExport {

    # Export PDB with RMSF values in B-factor column
    proc export_rmsf_pdb {filename {frame ""}} {
        set rmsf_data [::RMSDTK::Data::retrieve rmsf]
        if {[llength $rmsf_data] == 0} {
            error "No RMSF data available. Calculate RMSF first."
        }

        # Determine RMSF type
        set rmsf_type "residue"
        if {[catch {::RMSDTK::Data::retrieve rmsf_type} type] == 0} {
            set rmsf_type $type
        }

        set molid top
        set seltext [::RMSDTK::Config::get activeSelection]

        # Use reference frame if not specified
        if {$frame eq ""} {
            set frame [::RMSDTK::Input::get_actual_ref_frame]
        }

        puts "========================================="
        puts "PDB Export with RMSF in B-factor"
        puts "========================================="
        puts "Selection: $seltext"
        puts "Frame: $frame"
        puts "RMSF type: $rmsf_type"

        if {$rmsf_type eq "atom"} {
            export_with_atom_values $molid $seltext $frame $rmsf_data $filename
        } else {
            export_with_residue_values $molid $seltext $frame $rmsf_data $filename
        }

        puts "PDB exported with RMSF in B-factor column"
        puts "File: $filename"
        puts "========================================="
    }

    # Export with per-residue values
    proc export_with_residue_values {molid seltext frame values filename} {
        # Get residue list
        set sel [atomselect $molid $seltext frame $frame]
        set residues [lsort -unique -integer [$sel get residue]]
        $sel delete

        if {[llength $residues] != [llength $values]} {
            error "Residue/value count mismatch: [llength $residues] residues, [llength $values] values"
        }

        puts "  Mapping [llength $values] residue values to atoms..."

        # Create residue->value mapping
        set value_map [dict create]
        foreach residue $residues value $values {
            dict set value_map $residue $value
        }

        # Set beta (B-factor) for all atoms
        set all_sel [atomselect $molid "all" frame $frame]
        set all_residues [$all_sel get residue]

        set beta_values {}
        foreach atom_residue $all_residues {
            if {[dict exists $value_map $atom_residue]} {
                lappend beta_values [dict get $value_map $atom_residue]
            } else {
                lappend beta_values 0.0
            }
        }

        $all_sel set beta $beta_values

        # Write PDB
        $all_sel writepdb $filename
        $all_sel delete

        puts "  Exported [llength $beta_values] atoms with RMSF values"
    }

    # Export with per-atom values
    proc export_with_atom_values {molid seltext frame values filename} {
        set sel [atomselect $molid $seltext frame $frame]
        set sel_indices [$sel get index]

        if {[$sel num] != [llength $values]} {
            $sel delete
            error "Atom/value count mismatch: [$sel num] atoms, [llength $values] values"
        }

        $sel delete

        puts "  Setting beta values for [llength $values] atoms..."

        # Set beta for all atoms (0 for non-selected, RMSF for selected)
        set all_sel [atomselect $molid "all" frame $frame]
        set all_indices [$all_sel get index]

        # Initialize all beta values to 0
        set beta_values [lrepeat [llength $all_indices] 0.0]

        # Set beta values for selected atoms
        set value_index 0
        foreach index $sel_indices {
            set pos [lsearch $all_indices $index]
            if {$pos != -1} {
                lset beta_values $pos [lindex $values $value_index]
            }
            incr value_index
        }

        $all_sel set beta $beta_values

        # Write PDB
        $all_sel writepdb $filename
        $all_sel delete

        puts "  Exported [llength $beta_values] atoms with RMSF values"
    }

    # Export RMSD for a specific frame (per-atom displacement)
    proc export_frame_rmsd_pdb {filename frame refframe {selection "protein"}} {
        set molid top

        puts "========================================="
        puts "PDB Export with Frame RMSD in B-factor"
        puts "========================================="
        puts "Frame: $frame"
        puts "Reference frame: $refframe"
        puts "Selection: $selection"

        # Calculate per-atom RMSD for this frame
        set sel [atomselect $molid $selection frame $frame]
        set ref [atomselect $molid $selection frame $refframe]

        # Create "all atoms" selection for moving the entire molecule during fitting
        set all_atoms [atomselect $molid "all" frame $frame]

        # Align first - compute transformation from selection, but move ALL atoms
        set matrix [measure fit $sel $ref]
        $all_atoms move $matrix

        # Calculate per-atom displacement
        set displacements {}
        foreach coord_sel [$sel get {x y z}] coord_ref [$ref get {x y z}] {
            set dx [expr {[lindex $coord_sel 0] - [lindex $coord_ref 0]}]
            set dy [expr {[lindex $coord_sel 1] - [lindex $coord_ref 1]}]
            set dz [expr {[lindex $coord_sel 2] - [lindex $coord_ref 2]}]
            lappend displacements [expr {sqrt($dx*$dx + $dy*$dy + $dz*$dz)}]
        }

        $sel delete
        $ref delete
        $all_atoms delete

        # Export using per-atom values
        export_with_atom_values $molid $selection $frame $displacements $filename

        puts "PDB exported with frame RMSD in B-factor column"
        puts "File: $filename"
        puts "========================================="
    }

    # Export average structure with RMSF in B-factor
    proc export_average_structure_pdb {filename} {
        set rmsf_data [::RMSDTK::Data::retrieve rmsf]
        if {[llength $rmsf_data] == 0} {
            error "No RMSF data available. Calculate RMSF first."
        }

        set molid top
        set seltext [::RMSDTK::Config::get activeSelection]
        set start [::RMSDTK::Config::get trajectoryStart]
        set end [::RMSDTK::Config::get trajectoryEnd]
        set total_frames [molinfo $molid get numframes]

        # Validate frame range
        if {$start < 0} { set start 0 }
        if {$end < 0 || $end >= $total_frames} { set end [expr {$total_frames - 1}] }

        puts "========================================="
        puts "PDB Export with Average Structure"
        puts "========================================="
        puts "Frames: $start to $end"

        # Calculate average coordinates
        set sel [atomselect $molid $seltext]
        set nframes 0
        set avg_coords {}

        for {set i $start} {$i <= $end} {incr i} {
            $sel frame $i
            set coords [$sel get {x y z}]

            if {$nframes == 0} {
                set avg_coords $coords
            } else {
                # Add to running average
                set new_avg {}
                foreach avg $avg_coords coord $coords {
                    lassign $avg ax ay az
                    lassign $coord cx cy cz
                    lappend new_avg [list \
                        [expr {$ax + $cx}] \
                        [expr {$ay + $cy}] \
                        [expr {$az + $cz}]]
                }
                set avg_coords $new_avg
            }

            incr nframes
        }

        # Divide by number of frames
        set final_avg {}
        foreach coord $avg_coords {
            lassign $coord x y z
            lappend final_avg [list \
                [expr {$x / $nframes}] \
                [expr {$y / $nframes}] \
                [expr {$z / $nframes}]]
        }

        # Set average coordinates at reference frame
        $sel frame $start
        $sel set {x y z} $final_avg
        $sel delete

        puts "  Calculated average structure from $nframes frames"

        # Export with RMSF values
        export_rmsf_pdb $filename $start
    }

    # Get statistics for values in exported PDB
    proc get_export_statistics {} {
        set rmsf_data [::RMSDTK::Data::retrieve rmsf]
        if {[llength $rmsf_data] == 0} {
            error "No RMSF data available"
        }

        set stats [dict create]
        dict set stats min [::RMSDTK::Math::find_min $rmsf_data]
        dict set stats max [::RMSDTK::Math::find_max $rmsf_data]
        dict set stats mean [::RMSDTK::Math::calculate_mean $rmsf_data]
        dict set stats median [::RMSDTK::Math::calculate_median $rmsf_data]

        return $stats
    }
}
