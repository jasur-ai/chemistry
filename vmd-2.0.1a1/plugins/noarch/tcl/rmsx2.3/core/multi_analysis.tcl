################################################################################
# Multi-Molecule Analysis Module - Batch RMSD/RMSF analysis across molecules
################################################################################

namespace eval ::RMSDTK::MultiAnalysis {
    # Note: Molecule colors are now managed by MoleculeTable module
    # Colors are assigned when molecules are selected in the table
    # and can be retrieved via ::RMSDTK::MoleculeTable::get_molecule_color

    # Calculate RMSD for all selected molecules
    # Reference molecule:
    #   "self" - Each molecule fitted to its own reference frame
    #   <molid> - All molecules fitted to specified molecule's reference frame
    proc calculate_multi_rmsd {} {
        # Get selected molecules from table
        set selected [::RMSDTK::MoleculeTable::get_selected_molecules]

        if {[llength $selected] == 0} {
            puts "No molecules selected for analysis"
            return {}
        }

        # Get reference molecule setting ("self" or a molecule ID)
        set refMolecule [::RMSDTK::Config::get referenceMolecule]

        # Determine if using self-fitting or reference molecule fitting
        set use_self_fitting [expr {$refMolecule eq "self"}]

        # Validate reference molecule if not using self-fitting
        if {!$use_self_fitting} {
            if {![string is integer $refMolecule] || $refMolecule ni [molinfo list]} {
                puts "Error: Invalid reference molecule: $refMolecule"
                ::RMSDTK::StatusBar::error "Invalid reference molecule selected"
                return {}
            }
            set refMolid $refMolecule
        }

        puts "Starting multi-molecule RMSD analysis"
        if {$use_self_fitting} {
            puts "  Reference mode: Self (each molecule uses own reference)"
        } else {
            puts "  Reference molecule: $refMolid ([molinfo $refMolid get name])"
        }
        puts "  Selected molecules: $selected"

        # Store original top molecule to restore later
        set original_top [molinfo top]

        # Get shared configuration - selection for RMSD calculation
        set selString [::RMSDTK::Config::get activeSelection]

        # Get alignment selection (may be different from RMSD selection)
        set useSeparateAlign [::RMSDTK::Config::get useSeparateAlignmentSelection]
        if {$useSeparateAlign} {
            set alignString [::RMSDTK::Config::get activeAlignmentSelection]
            puts "  Using separate alignment selection: $alignString"
        } else {
            set alignString $selString
        }

        # Get the actual reference frame
        set refFrame [::RMSDTK::Input::get_actual_ref_frame]

        # For reference molecule mode, create reference selections from that molecule
        set ref ""
        set align_ref ""
        set ref_natoms 0
        set align_ref_natoms 0
        if {!$use_self_fitting} {
            # Validate reference frame for the reference molecule
            set ref_nframes [molinfo $refMolid get numframes]
            if {$refFrame >= $ref_nframes} {
                set refFrame 0
                puts "  Warning: Reference frame adjusted to 0 (was >= $ref_nframes)"
            }
            if {$refFrame < 0} {
                # Average mode - compute average structure of reference molecule
                puts "  Computing average structure of reference molecule..."
                set ref_end [expr {$ref_nframes - 1}]
                set do_align [::RMSDTK::Config::get alignBeforeCalculation]
                set avg_coords [compute_average_coordinates $refMolid $selString $alignString 0 $ref_end 1 $do_align]

                # Save original frame 0 coordinates before overwriting
                set temp_sel [atomselect $refMolid $selString frame 0]
                set saved_ref_coords [$temp_sel get {x y z}]
                $temp_sel set {x y z} $avg_coords
                $temp_sel delete

                set refFrame 0
                set restore_ref_frame 1
                puts "  Average structure set on frame 0 of reference molecule (original saved)"
            }

            puts "  Reference frame: $refFrame"

            # Create reference selection for RMSD calculation
            set ref [atomselect $refMolid $selString frame $refFrame]
            set ref_natoms [$ref num]

            if {$ref_natoms == 0} {
                $ref delete
                puts "Error: Reference selection '$selString' has no atoms in molecule $refMolid"
                ::RMSDTK::StatusBar::error "Reference selection has no atoms"
                return {}
            }

            # Create reference selection for alignment (may be different)
            if {$useSeparateAlign} {
                set align_ref [atomselect $refMolid $alignString frame $refFrame]
                set align_ref_natoms [$align_ref num]
                if {$align_ref_natoms == 0} {
                    $ref delete
                    $align_ref delete
                    puts "Error: Alignment selection '$alignString' has no atoms in molecule $refMolid"
                    ::RMSDTK::StatusBar::error "Alignment selection has no atoms"
                    return {}
                }
                puts "  Alignment selection: $align_ref_natoms atoms"
            } else {
                set align_ref $ref
                set align_ref_natoms $ref_natoms
            }

            puts "  RMSD selection: $ref_natoms atoms"
        } else {
            puts "  Reference frame: $refFrame (applied per molecule)"
        }

        # Results dictionary: {molid -> {name frames values}}
        set results [dict create]
        set mol_count [llength $selected]
        set current_mol 0
        if {![info exists restore_ref_frame]} { set restore_ref_frame 0 }

        try {
            foreach molid $selected {
                incr current_mol

                # Update status
                ::RMSDTK::MoleculeTable::set_status $molid "running"
                ::RMSDTK::StatusBar::running "Analyzing molecule $current_mol of $mol_count (ID: $molid)..."
                update idletasks

                # Get molecule info
                set mol_name [molinfo $molid get name]
                set mol_nframes [molinfo $molid get numframes]

                # Get per-molecule trajectory settings from table
                lassign [::RMSDTK::MoleculeTable::get_trajectory_settings $molid] mol_start mol_end mol_step

                # Validate and adjust frame range for this molecule
                if {$mol_start >= $mol_nframes} {
                    set mol_start 0
                }
                if {$mol_end >= $mol_nframes || $mol_end < 0} {
                    set mol_end [expr {$mol_nframes - 1}]
                }
                if {$mol_start > $mol_end} {
                    set mol_start 0
                    set mol_end [expr {$mol_nframes - 1}]
                }

                puts "  Molecule $molid ($mol_name): frames $mol_start to $mol_end step $mol_step"

                # Calculate RMSD for this molecule
                if {[catch {
                    if {!$use_self_fitting} {
                        # Fit to reference molecule (using alignment selection for fit, RMSD selection for measure)
                        set rmsd_data [calculate_single_molecule_rmsd_vs_ref $molid $selString $alignString \
                            $mol_start $mol_end $mol_step $ref $ref_natoms $align_ref $align_ref_natoms]
                    } else {
                        # Fit to own reference (self mode)
                        set rmsd_data [calculate_single_molecule_rmsd $molid $selString $alignString \
                            $mol_start $mol_end $mol_step [::RMSDTK::Config::get referenceFrameMode]]
                    }

                    # Store results
                    dict set results $molid name $mol_name
                    dict set results $molid frames [generate_frame_list $mol_start $mol_end $mol_step]
                    dict set results $molid values $rmsd_data

                    ::RMSDTK::MoleculeTable::set_status $molid "computed"
                    puts "  Molecule $molid: [llength $rmsd_data] RMSD values calculated"

                } err]} {
                    puts "  Error analyzing molecule $molid: $err"
                    ::RMSDTK::MoleculeTable::set_status $molid "error"
                    dict set results $molid name $mol_name
                    dict set results $molid error $err
                }
            }
        } finally {
            # Clean up reference selections
            if {$ref ne ""} {
                catch {$ref delete}
            }
            # Only delete align_ref if it's separate from ref
            if {$useSeparateAlign && $align_ref ne "" && $align_ref ne $ref} {
                catch {$align_ref delete}
            }
            # Restore original frame 0 coordinates if we overwrote them with average
            if {$restore_ref_frame} {
                catch {
                    set restore_sel [atomselect $refMolid $selString frame 0]
                    $restore_sel set {x y z} $saved_ref_coords
                    $restore_sel delete
                    puts "  Restored original frame 0 coordinates for reference molecule $refMolid"
                }
            }
        }

        # Restore original top molecule
        if {$original_top in [molinfo list]} {
            mol top $original_top
        }

        # Store results
        ::RMSDTK::Data::store multi_rmsd $results

        ::RMSDTK::StatusBar::idle "Multi-molecule RMSD complete: $mol_count molecules analyzed"
        puts "Multi-molecule RMSD analysis complete"

        return $results
    }

    # Calculate RMSD for a single molecule against a reference selection (internal helper)
    # selString: selection for RMSD calculation
    # alignString: selection for alignment (may be different)
    # ref: atomselect object for RMSD reference
    # align_ref: atomselect object for alignment reference
    proc calculate_single_molecule_rmsd_vs_ref {molid selString alignString start end step ref ref_natoms align_ref align_ref_natoms} {
        # Create selection for RMSD calculation
        set sel [atomselect $molid $selString]

        # Create selection for alignment (may be the same as sel)
        if {$alignString eq $selString} {
            set align_sel $sel
        } else {
            set align_sel [atomselect $molid $alignString]
        }

        # Create "all atoms" selection for moving the entire molecule during fitting
        set all_atoms [atomselect $molid "all"]

        # Check if alignment is enabled
        set do_align [::RMSDTK::Config::get alignBeforeCalculation]

        try {
            # Validate atom count matches for RMSD selection
            set sel_natoms [$sel num]
            if {$sel_natoms != $ref_natoms} {
                error "Atom count mismatch: molecule $molid has $sel_natoms atoms, reference has $ref_natoms atoms for RMSD selection '$selString'"
            }

            # Validate atom count matches for alignment selection
            set align_sel_natoms [$align_sel num]
            if {$align_sel_natoms != $align_ref_natoms} {
                error "Atom count mismatch: molecule $molid has $align_sel_natoms atoms, reference has $align_ref_natoms atoms for alignment selection '$alignString'"
            }

            set nframes [molinfo $molid get numframes]

            # Perform fitting and RMSD calculation for each frame
            set rmsd_data {}
            for {set i $start} {$i <= $end && $i < $nframes} {incr i $step} {
                $sel frame $i
                $align_sel frame $i
                $all_atoms frame $i

                # Fit this frame to reference using ALIGNMENT selection (if alignment enabled)
                # Compute transformation from alignment selection, but move ALL atoms
                if {$do_align} {
                    set trans_mat [measure fit $align_sel $align_ref]
                    $all_atoms move $trans_mat
                }

                # Calculate RMSD against reference using RMSD selection
                set rmsd_value [measure rmsd $sel $ref]
                lappend rmsd_data $rmsd_value
            }

            return $rmsd_data

        } finally {
            catch {$sel delete}
            if {$alignString ne $selString} {
                catch {$align_sel delete}
            }
            catch {$all_atoms delete}
        }
    }

    # Compute average coordinates across trajectory frames
    # Returns a list of {x y z} coordinates for each atom, averaged across all frames
    # If do_align is true, frames are first aligned to the start frame before averaging
    proc compute_average_coordinates {molid selString alignString start end step do_align} {
        set sel [atomselect $molid $selString]
        set natoms [$sel num]

        # If alignment is enabled, first align all frames to the start frame
        if {$do_align} {
            set align_ref [atomselect $molid $alignString frame $start]
            set align_sel [atomselect $molid $alignString]
            set all_atoms [atomselect $molid "all"]

            set nframes [molinfo $molid get numframes]
            for {set f $start} {$f <= $end && $f < $nframes} {incr f $step} {
                $align_sel frame $f
                $all_atoms frame $f
                set trans_mat [measure fit $align_sel $align_ref]
                $all_atoms move $trans_mat
            }

            $align_ref delete
            $align_sel delete
            $all_atoms delete
        }

        # Initialize coordinate accumulators
        set sum_x [lrepeat $natoms 0.0]
        set sum_y [lrepeat $natoms 0.0]
        set sum_z [lrepeat $natoms 0.0]
        set frame_count 0

        # Accumulate coordinates from all frames in range
        set nframes [molinfo $molid get numframes]
        for {set f $start} {$f <= $end && $f < $nframes} {incr f $step} {
            $sel frame $f
            set coords [$sel get {x y z}]

            for {set i 0} {$i < $natoms} {incr i} {
                set atom_coords [lindex $coords $i]
                lset sum_x $i [expr {[lindex $sum_x $i] + [lindex $atom_coords 0]}]
                lset sum_y $i [expr {[lindex $sum_y $i] + [lindex $atom_coords 1]}]
                lset sum_z $i [expr {[lindex $sum_z $i] + [lindex $atom_coords 2]}]
            }
            incr frame_count
        }

        $sel delete

        # Compute mean coordinates
        set avg_coords {}
        for {set i 0} {$i < $natoms} {incr i} {
            set avg_x [expr {[lindex $sum_x $i] / double($frame_count)}]
            set avg_y [expr {[lindex $sum_y $i] / double($frame_count)}]
            set avg_z [expr {[lindex $sum_z $i] / double($frame_count)}]
            lappend avg_coords [list $avg_x $avg_y $avg_z]
        }

        puts "  Computed average structure from $frame_count frames ($natoms atoms)"
        return $avg_coords
    }

    # Calculate RMSD for a single molecule against itself (self mode)
    # selString: selection for RMSD calculation
    # alignString: selection for alignment (may be different)
    proc calculate_single_molecule_rmsd {molid selString alignString start end step refMode} {
        # Check if alignment is enabled
        set do_align [::RMSDTK::Config::get alignBeforeCalculation]

        # Determine reference frame
        set refFrame 0
        switch $refMode {
            "current" {
                set refFrame [molinfo $molid get frame]
            }
            "average" {
                set refFrame -1
            }
            "frame" {
                set refFrame [::RMSDTK::Config::get refFrame]
                # Validate reference frame for this molecule
                set nframes [molinfo $molid get numframes]
                if {$refFrame >= $nframes} {
                    set refFrame 0
                }
            }
        }

        # Track if alignment was already performed (for average mode)
        set alignment_done 0

        # Handle average structure mode
        set saved_start_coords {}
        if {$refFrame == -1} {
            # Compute average coordinates (this also aligns frames if do_align is true)
            puts "  Computing average structure as reference..."
            set avg_coords [compute_average_coordinates $molid $selString $alignString $start $end $step $do_align]

            # Save original start frame coordinates before overwriting
            set temp_sel [atomselect $molid $selString frame $start]
            set saved_start_coords [$temp_sel get {x y z}]
            $temp_sel set {x y z} $avg_coords
            $temp_sel delete

            set refFrame $start
            set alignment_done $do_align  ;# Alignment was done during average computation
        }

        # Create selections for RMSD calculation
        set ref [atomselect $molid $selString frame $refFrame]
        set sel [atomselect $molid $selString]

        # Create selections for alignment (may be the same)
        if {$alignString eq $selString} {
            set align_ref $ref
            set align_sel $sel
        } else {
            set align_ref [atomselect $molid $alignString frame $refFrame]
            set align_sel [atomselect $molid $alignString]
        }

        # Create "all atoms" selection for moving the entire molecule during fitting
        set all_atoms [atomselect $molid "all"]

        try {
            # Fit trajectory
            set nframes [molinfo $molid get numframes]

            # Perform fitting using ALIGNMENT selection (if alignment enabled)
            # Skip if already done during average structure computation
            # Compute transformation from alignment selection, but move ALL atoms
            if {$do_align && !$alignment_done} {
                for {set i $start} {$i <= $end && $i < $nframes} {incr i $step} {
                    $align_sel frame $i
                    $all_atoms frame $i
                    set trans_mat [measure fit $align_sel $align_ref]
                    $all_atoms move $trans_mat
                }
            }

            # Calculate RMSD for each frame using RMSD selection
            set rmsd_data {}
            for {set i $start} {$i <= $end && $i < $nframes} {incr i $step} {
                $sel frame $i
                set rmsd_value [measure rmsd $sel $ref]
                lappend rmsd_data $rmsd_value
            }

            return $rmsd_data

        } finally {
            catch {$sel delete}
            catch {$ref delete}
            if {$alignString ne $selString} {
                catch {$align_sel delete}
                catch {$align_ref delete}
            }
            catch {$all_atoms delete}
            # Restore original start frame coordinates if we overwrote them with average
            if {[llength $saved_start_coords] > 0} {
                catch {
                    set restore_sel [atomselect $molid $selString frame $start]
                    $restore_sel set {x y z} $saved_start_coords
                    $restore_sel delete
                }
            }
        }
    }

    # Calculate RMSF for all selected molecules
    # Reference molecule:
    #   "self" - Each molecule fitted to its own reference frame
    #   <molid> - All molecules fitted to specified molecule's reference frame
    proc calculate_multi_rmsf {} {
        # Get selected molecules from table
        set selected [::RMSDTK::MoleculeTable::get_selected_molecules]

        if {[llength $selected] == 0} {
            puts "No molecules selected for analysis"
            return {}
        }

        # Get reference molecule setting ("self" or a molecule ID)
        set refMolecule [::RMSDTK::Config::get referenceMolecule]

        # Determine if using self-fitting or reference molecule fitting
        set use_self_fitting [expr {$refMolecule eq "self"}]

        # Validate reference molecule if not using self-fitting
        if {!$use_self_fitting} {
            if {![string is integer $refMolecule] || $refMolecule ni [molinfo list]} {
                puts "Error: Invalid reference molecule: $refMolecule"
                ::RMSDTK::StatusBar::error "Invalid reference molecule selected"
                return {}
            }
            set refMolid $refMolecule
        }

        puts "Starting multi-molecule RMSF analysis"
        if {$use_self_fitting} {
            puts "  Reference mode: Self (each molecule uses own reference)"
        } else {
            puts "  Reference molecule: $refMolid ([molinfo $refMolid get name])"
        }
        puts "  Selected molecules: $selected"

        # Store original top molecule
        set original_top [molinfo top]

        # Get shared configuration - selection for RMSF calculation
        set selString [::RMSDTK::Config::get activeSelection]

        # Get alignment selection (may be different from RMSF selection)
        set useSeparateAlign [::RMSDTK::Config::get useSeparateAlignmentSelection]
        if {$useSeparateAlign} {
            set alignString [::RMSDTK::Config::get activeAlignmentSelection]
            puts "  Using separate alignment selection: $alignString"
        } else {
            set alignString $selString
        }

        # Get the actual reference frame
        set refFrame [::RMSDTK::Input::get_actual_ref_frame]

        # For reference molecule mode, create reference selections from that molecule
        set ref ""
        set align_ref ""
        set ref_natoms 0
        set align_ref_natoms 0
        if {!$use_self_fitting} {
            # Validate reference frame for the reference molecule
            set ref_nframes [molinfo $refMolid get numframes]
            if {$refFrame >= $ref_nframes} {
                set refFrame 0
                puts "  Warning: Reference frame adjusted to 0 (was >= $ref_nframes)"
            }
            if {$refFrame < 0} {
                # Average mode - compute average structure of reference molecule
                puts "  Computing average structure of reference molecule..."
                set ref_end [expr {$ref_nframes - 1}]
                set do_align [::RMSDTK::Config::get alignBeforeCalculation]
                set avg_coords [compute_average_coordinates $refMolid $selString $alignString 0 $ref_end 1 $do_align]

                # Save original frame 0 coordinates before overwriting
                set temp_sel [atomselect $refMolid $selString frame 0]
                set saved_ref_coords [$temp_sel get {x y z}]
                $temp_sel set {x y z} $avg_coords
                $temp_sel delete

                set refFrame 0
                set restore_ref_frame 1
                puts "  Average structure set on frame 0 of reference molecule (original saved)"
            }

            puts "  Reference frame: $refFrame"

            # Create reference selection for RMSF calculation
            set ref [atomselect $refMolid $selString frame $refFrame]
            set ref_natoms [$ref num]

            if {$ref_natoms == 0} {
                $ref delete
                puts "Error: Reference selection '$selString' has no atoms in molecule $refMolid"
                ::RMSDTK::StatusBar::error "Reference selection has no atoms"
                return {}
            }

            # Create reference selection for alignment (may be different)
            if {$useSeparateAlign} {
                set align_ref [atomselect $refMolid $alignString frame $refFrame]
                set align_ref_natoms [$align_ref num]
                if {$align_ref_natoms == 0} {
                    $ref delete
                    $align_ref delete
                    puts "Error: Alignment selection '$alignString' has no atoms in molecule $refMolid"
                    ::RMSDTK::StatusBar::error "Alignment selection has no atoms"
                    return {}
                }
                puts "  Alignment selection: $align_ref_natoms atoms"
            } else {
                set align_ref $ref
                set align_ref_natoms $ref_natoms
            }

            puts "  RMSF selection: $ref_natoms atoms"
        } else {
            puts "  Reference frame: $refFrame (applied per molecule)"
        }

        # Results dictionary
        set results [dict create]
        set mol_count [llength $selected]
        set current_mol 0
        if {![info exists restore_ref_frame]} { set restore_ref_frame 0 }

        try {
            foreach molid $selected {
                incr current_mol

                ::RMSDTK::MoleculeTable::set_status $molid "running"
                ::RMSDTK::StatusBar::running "Analyzing molecule $current_mol of $mol_count (ID: $molid)..."
                update idletasks

                mol top $molid

                set mol_name [molinfo $molid get name]
                set mol_nframes [molinfo $molid get numframes]

                # Get per-molecule trajectory settings from table
                lassign [::RMSDTK::MoleculeTable::get_trajectory_settings $molid] mol_start mol_end mol_step

                # Validate and adjust frame range
                if {$mol_start >= $mol_nframes} {
                    set mol_start 0
                }
                if {$mol_end >= $mol_nframes || $mol_end < 0} {
                    set mol_end [expr {$mol_nframes - 1}]
                }

                puts "  Molecule $molid ($mol_name): frames $mol_start to $mol_end step $mol_step"

                if {[catch {
                    if {!$use_self_fitting} {
                        # Fit to reference molecule (using alignment selection for fit)
                        set rmsf_data [calculate_single_molecule_rmsf_vs_ref $molid $selString $alignString \
                            $mol_start $mol_end $mol_step $ref $ref_natoms $align_ref $align_ref_natoms]
                    } else {
                        # Fit to own reference (self mode)
                        set rmsf_data [calculate_single_molecule_rmsf $molid $selString $alignString \
                            $mol_start $mol_end $mol_step $refFrame]
                    }

                    dict set results $molid name $mol_name
                    dict set results $molid residues [get_residues_for_molecule $molid $selString]
                    dict set results $molid values $rmsf_data

                    ::RMSDTK::MoleculeTable::set_status $molid "computed"
                    puts "  Molecule $molid: [llength $rmsf_data] RMSF values calculated"

                } err]} {
                    puts "  Error analyzing molecule $molid: $err"
                    ::RMSDTK::MoleculeTable::set_status $molid "error"
                    dict set results $molid name $mol_name
                    dict set results $molid error $err
                }
            }
        } finally {
            # Clean up reference selections
            if {$ref ne ""} {
                catch {$ref delete}
            }
            if {$useSeparateAlign && $align_ref ne "" && $align_ref ne $ref} {
                catch {$align_ref delete}
            }
            # Restore original frame 0 coordinates if we overwrote them with average
            if {$restore_ref_frame} {
                catch {
                    set restore_sel [atomselect $refMolid $selString frame 0]
                    $restore_sel set {x y z} $saved_ref_coords
                    $restore_sel delete
                    puts "  Restored original frame 0 coordinates for reference molecule $refMolid"
                }
            }
        }

        # Restore original top molecule
        if {$original_top in [molinfo list]} {
            mol top $original_top
        }

        ::RMSDTK::Data::store multi_rmsf $results

        # Note: Colors are already assigned by MoleculeTable when molecules are selected

        ::RMSDTK::StatusBar::idle "Multi-molecule RMSF complete: $mol_count molecules analyzed"

        return $results
    }

    # Calculate RMSF for a single molecule against a reference selection (internal helper)
    # selString: selection for RMSF calculation
    # alignString: selection for alignment (may be different)
    # ref: atomselect object for RMSF reference
    # align_ref: atomselect object for alignment reference
    proc calculate_single_molecule_rmsf_vs_ref {molid selString alignString start end step ref ref_natoms align_ref align_ref_natoms} {
        # Create selection for RMSF calculation
        set sel [atomselect $molid $selString]

        # Create selection for alignment (may be the same as sel)
        if {$alignString eq $selString} {
            set align_sel $sel
        } else {
            set align_sel [atomselect $molid $alignString]
        }

        # Create "all atoms" selection for moving the entire molecule during fitting
        set all_atoms [atomselect $molid "all"]

        # Check if alignment is enabled
        set do_align [::RMSDTK::Config::get alignBeforeCalculation]

        try {
            # Validate atom count matches for RMSF selection
            set sel_natoms [$sel num]
            if {$sel_natoms != $ref_natoms} {
                error "Atom count mismatch: molecule $molid has $sel_natoms atoms, reference has $ref_natoms atoms for RMSF selection '$selString'"
            }

            # Validate atom count matches for alignment selection
            set align_sel_natoms [$align_sel num]
            if {$align_sel_natoms != $align_ref_natoms} {
                error "Atom count mismatch: molecule $molid has $align_sel_natoms atoms, reference has $align_ref_natoms atoms for alignment selection '$alignString'"
            }

            set nframes [molinfo $molid get numframes]

            # Fit each frame to the external reference using ALIGNMENT selection (if alignment enabled)
            # Compute transformation from alignment selection, but move ALL atoms
            if {$do_align} {
                for {set i $start} {$i <= $end && $i < $nframes} {incr i $step} {
                    $align_sel frame $i
                    $all_atoms frame $i
                    set trans_mat [measure fit $align_sel $align_ref]
                    $all_atoms move $trans_mat
                }
            }

            # Calculate RMSF per residue using RMSF selection
            set rmsf_data [measure rmsfperresidue $sel first $start last $end step $step]

            return $rmsf_data

        } finally {
            catch {$sel delete}
            if {$alignString ne $selString} {
                catch {$align_sel delete}
            }
            catch {$all_atoms delete}
        }
    }

    # Calculate RMSF for a single molecule fitted to its own reference (internal helper)
    # selString: selection for RMSF calculation
    # alignString: selection for alignment (may be different)
    proc calculate_single_molecule_rmsf {molid selString alignString start end step refFrame} {
        # Create selection for RMSF calculation
        set sel [atomselect $molid $selString]

        # Create selection for alignment (may be the same as sel)
        if {$alignString eq $selString} {
            set align_sel $sel
        } else {
            set align_sel [atomselect $molid $alignString]
        }

        # Create "all atoms" selection for moving the entire molecule during fitting
        set all_atoms [atomselect $molid "all"]

        # Check if alignment is enabled
        set do_align [::RMSDTK::Config::get alignBeforeCalculation]

        try {
            # Validate and adjust reference frame for this molecule
            set nframes [molinfo $molid get numframes]
            if {$refFrame < 0 || $refFrame >= $nframes} {
                set refFrame $start
            }

            # Fit trajectory to own reference frame using ALIGNMENT selection (if alignment enabled)
            # Compute transformation from alignment selection, but move ALL atoms
            if {$do_align} {
                set align_ref [atomselect $molid $alignString frame $refFrame]

                for {set i $start} {$i <= $end && $i < $nframes} {incr i $step} {
                    $align_sel frame $i
                    $all_atoms frame $i
                    set trans_mat [measure fit $align_sel $align_ref]
                    $all_atoms move $trans_mat
                }
                $align_ref delete
            }

            # Calculate RMSF per residue using RMSF selection
            set rmsf_data [measure rmsfperresidue $sel first $start last $end step $step]

            return $rmsf_data

        } finally {
            catch {$sel delete}
            if {$alignString ne $selString} {
                catch {$align_sel delete}
            }
            catch {$all_atoms delete}
        }
    }

    # Get residue list for a molecule
    proc get_residues_for_molecule {molid selString} {
        set sel [atomselect $molid $selString frame 0]
        try {
            set residues [lsort -unique -integer [$sel get residue]]
            return $residues
        } finally {
            catch {$sel delete}
        }
    }

    # Generate frame list from start/end/step
    proc generate_frame_list {start end step} {
        set frames {}
        for {set i $start} {$i <= $end} {incr i $step} {
            lappend frames $i
        }
        return $frames
    }

    # Get color assigned to a molecule (delegates to MoleculeTable)
    proc get_molecule_color {molid} {
        return [::RMSDTK::MoleculeTable::get_molecule_color $molid]
    }

    # Get all molecule colors (delegates to MoleculeTable)
    proc get_all_molecule_colors {} {
        return [::RMSDTK::MoleculeTable::get_all_molecule_colors]
    }

    # Check if multi-molecule results exist
    proc has_multi_rmsd {} {
        set data [::RMSDTK::Data::retrieve multi_rmsd]
        return [expr {$data ne "" && [dict size $data] > 0}]
    }

    proc has_multi_rmsf {} {
        set data [::RMSDTK::Data::retrieve multi_rmsf]
        return [expr {$data ne "" && [dict size $data] > 0}]
    }

    # Clear multi-molecule results
    proc clear_multi_results {} {
        ::RMSDTK::Data::clear multi_rmsd
        ::RMSDTK::Data::clear multi_rmsf
        ::RMSDTK::Data::clear multi_wrmsd
        # Note: molecule_colors is managed by MoleculeTable and persists with selection
        ::RMSDTK::MoleculeTable::clear_all_status
    }

    # Get summary statistics for multi-molecule results
    proc get_multi_rmsd_summary {} {
        set data [::RMSDTK::Data::retrieve multi_rmsd]
        if {$data eq "" || [dict size $data] == 0} {
            return {}
        }

        set summary [dict create]

        dict for {molid mol_data} $data {
            if {[dict exists $mol_data error]} {
                dict set summary $molid status "error"
                dict set summary $molid message [dict get $mol_data error]
                continue
            }

            set values [dict get $mol_data values]
            if {[llength $values] == 0} continue

            set minmax [::RMSDTK::Math::find_min_max $values]
            dict set summary $molid name [dict get $mol_data name]
            dict set summary $molid count [llength $values]
            dict set summary $molid min [lindex $minmax 0]
            dict set summary $molid max [lindex $minmax 1]
            dict set summary $molid mean [::RMSDTK::Math::calculate_mean $values]
            dict set summary $molid stddev [::RMSDTK::Math::calculate_stddev $values]
        }

        return $summary
    }

    # Validate selected molecules before analysis
    proc validate_selection {} {
        set errors [::RMSDTK::MoleculeTable::validate_selected_molecules]
        if {[llength $errors] > 0} {
            puts "Validation errors:"
            foreach err $errors {
                puts "  - $err"
            }
            return 0
        }
        return 1
    }
}
