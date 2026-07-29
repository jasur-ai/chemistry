################################################################################
# Structure Coloring Module
# Colors VMD molecular structures by RMSD/RMSF values
################################################################################

namespace eval ::RMSDTK::StructureColor {
    variable current_rep ""

    # Configure VMD to use user2 for thickness modulation
    proc configure_thickness_modulation {} {
        global env
        set env(VMDMODULATENEWCARTOON) "user2"
        set env(VMDMODULATENEWTUBE) "user2"
        set env(VMDMODULATENEWRIBBONS) "user2"
        puts "  Thickness modulation: user2 field"
    }

    # Configure VMD modulation based on the target field for coloring
    # Sets VMDMODULATENEWTUBE to match the field being used
    proc configure_modulation_for_field {target_field} {
        global env
        switch $target_field {
            "beta" {
                set env(VMDMODULATENEWTUBE) "beta"
                puts "  Modulation field: beta"
            }
            "user" {
                set env(VMDMODULATENEWTUBE) "user"
                puts "  Modulation field: user"
            }
            "user2" {
                set env(VMDMODULATENEWTUBE) "user2"
                puts "  Modulation field: user2"
            }
            default {
                # For other fields (user3, user4, occupancy, charge), no modulation change
            }
        }
    }

    # Color all selected molecules by their RMSF values
    # Values are normalized to 0-1024 (VMD's color range) for user field
    # Values are normalized to 0-1 for user2 field (used for thickness)
    # RMSF is per-residue and applied to all frames
    proc color_by_rmsf {} {
        set selection [::RMSDTK::Config::get activeSelection]

        # Configure thickness modulation
        configure_thickness_modulation

        # Check for multi-molecule data first
        set multi_data [::RMSDTK::Data::retrieve multi_rmsf]

        if {[dict size $multi_data] > 0} {
            # Multi-molecule mode
            return [color_multi_molecules_by_rmsf $multi_data $selection]
        }

        # Single molecule mode - use top molecule
        set rmsf_data [::RMSDTK::Data::retrieve rmsf]
        if {[llength $rmsf_data] == 0} {
            error "No RMSF data available. Calculate RMSF first."
        }

        set molid [molinfo top]
        return [color_single_molecule_by_rmsf $molid $rmsf_data $selection]
    }

    # Color multiple molecules by their RMSF data
    proc color_multi_molecules_by_rmsf {multi_data selection} {
        # First, find global min/max across all molecules for consistent coloring
        set all_values {}
        dict for {molid mol_data} $multi_data {
            if {[dict exists $mol_data values]} {
                set all_values [concat $all_values [dict get $mol_data values]]
            }
        }

        if {[llength $all_values] == 0} {
            error "No RMSF values found in multi-molecule data"
        }

        set global_min [::RMSDTK::Math::find_min $all_values]
        set global_max [::RMSDTK::Math::find_max $all_values]

        puts "Coloring [dict size $multi_data] molecules by RMSF..."
        puts "  Global RMSF range: [format %.3f $global_min] - [format %.3f $global_max] Å"

        set colored_count 0

        dict for {molid mol_data} $multi_data {
            if {![dict exists $mol_data values]} continue
            if {$molid ni [molinfo list]} continue

            set rmsf_values [dict get $mol_data values]
            set mol_name [dict get $mol_data name]

            # Get residue list if available
            if {[dict exists $mol_data residues]} {
                set residues [dict get $mol_data residues]
            } else {
                # Get residues from selection
                set sel [atomselect $molid $selection]
                set residues [lsort -unique -integer [$sel get residue]]
                $sel delete
            }

            # Apply RMSF values to user field
            set res_count [apply_rmsf_to_user_field $molid $selection $residues $rmsf_values $global_min $global_max]

            puts "  Molecule $molid ($mol_name): $res_count residues colored"
            incr colored_count
        }

        puts "Colored $colored_count molecules by RMSF"
        return [dict create molecules $colored_count min $global_min max $global_max]
    }

    # Color a single molecule by RMSF data
    proc color_single_molecule_by_rmsf {molid rmsf_data selection} {
        set min_val [::RMSDTK::Math::find_min $rmsf_data]
        set max_val [::RMSDTK::Math::find_max $rmsf_data]

        puts "Coloring molecule $molid by RMSF..."
        puts "  RMSF range: [format %.3f $min_val] - [format %.3f $max_val] Å"

        # Get residues from selection
        set sel [atomselect $molid $selection]
        set residues [lsort -unique -integer [$sel get residue]]
        $sel delete

        # Apply normalized values to user field
        set res_count [apply_rmsf_to_user_field $molid $selection $residues $rmsf_data $min_val $max_val]

        puts "  $res_count residues colored"
        return [dict create molecules 1 min $min_val max $max_val residues $res_count]
    }

    # Apply RMSF values to user fields, normalized to 0-1024 (user) and 0-100 (user2)
    # Sets the same value for all frames (RMSF is frame-independent)
    proc apply_rmsf_to_user_field {molid selection residues rmsf_values min_val max_val} {
        set range [expr {$max_val - $min_val}]
        if {$range <= 0} {
            set range 1.0  ;# Prevent division by zero
        }

        set nframes [molinfo $molid get numframes]
        set res_count 0

        foreach residue $residues rmsf_value $rmsf_values {
            if {$residue eq "" || $rmsf_value eq ""} continue

            # Normalize to 0-1 range (base)
            set norm_01 [expr {($rmsf_value - $min_val) / $range}]
            if {$norm_01 < 0} {set norm_01 0}
            if {$norm_01 > 1} {set norm_01 1}

            # Scale to 0-1024 range (for user - color)
            set norm_1024 [expr {$norm_01 * 1024.0}]

            # Scale to 0-100 range (for user2 - thickness)
            set norm_100 [expr {$norm_01 * 100.0}]

            # Create selection once per residue, update frame in loop
            set sel [atomselect $molid "residue $residue"]
            for {set frame 0} {$frame < $nframes} {incr frame} {
                $sel frame $frame
                $sel set user $norm_1024
                $sel set user2 $norm_100
            }
            $sel delete

            incr res_count
        }

        return $res_count
    }

    # Get RMSF range from current data (single or multi-molecule)
    proc get_rmsf_range {} {
        # Check multi-molecule data first
        set multi_data [::RMSDTK::Data::retrieve multi_rmsf]
        if {[dict size $multi_data] > 0} {
            set all_values {}
            dict for {molid mol_data} $multi_data {
                if {[dict exists $mol_data values]} {
                    set all_values [concat $all_values [dict get $mol_data values]]
                }
            }
            if {[llength $all_values] > 0} {
                return [dict create \
                    min [::RMSDTK::Math::find_min $all_values] \
                    max [::RMSDTK::Math::find_max $all_values]]
            }
        }

        # Fall back to single molecule data
        set rmsf_data [::RMSDTK::Data::retrieve rmsf]
        if {[llength $rmsf_data] == 0} {
            return [dict create min 0.0 max 1.0]
        }
        return [dict create \
            min [::RMSDTK::Math::find_min $rmsf_data] \
            max [::RMSDTK::Math::find_max $rmsf_data]]
    }

    # Legacy: Color by per-residue values (kept for compatibility)
    proc color_by_residue_values {molid seltext values colorscale min_val max_val} {
        variable current_rep

        # Get residue list
        set sel [atomselect $molid $seltext]
        set residues [lsort -unique -integer [$sel get residue]]
        $sel delete

        if {[llength $residues] != [llength $values]} {
            error "Mismatch: [llength $residues] residues, [llength $values] values"
        }

        # Find min/max for scaling
        if {$min_val eq ""} {
            set min_val [::RMSDTK::Math::find_min $values]
        }
        if {$max_val eq ""} {
            set max_val [::RMSDTK::Math::find_max $values]
        }

        puts "  Value range: [format %.3f $min_val] - [format %.3f $max_val]"
        puts "  Coloring by residue..."

        # Set user field for all atoms based on residue values
        foreach residue $residues value $values {
            set sel [atomselect $molid "residue $residue"]
            $sel set user $value
            $sel delete
        }

        # Create or update representation
        if {$current_rep ne "" && [mol repindex $molid $current_rep] != -1} {
            mol delrep $current_rep $molid
        }

        set repid [molinfo $molid get numreps]
        mol color User
        mol representation NewCartoon
        mol selection $seltext
        mol addrep $molid

        # Set color scale
        mol scaleminmax $molid $repid $min_val $max_val

        set current_rep $repid

        puts "  Structure colored by RMSF values (representation $repid)"
        return $repid
    }

    # Color by per-atom values
    proc color_by_atom_values {molid seltext values colorscale min_val max_val} {
        variable current_rep

        set sel [atomselect $molid $seltext]

        if {[$sel num] != [llength $values]} {
            $sel delete
            error "Mismatch: [$sel num] atoms, [llength $values] values"
        }

        # Set user field
        $sel set user $values
        $sel delete

        # Find min/max
        if {$min_val eq ""} {
            set min_val [::RMSDTK::Math::find_min $values]
        }
        if {$max_val eq ""} {
            set max_val [::RMSDTK::Math::find_max $values]
        }

        puts "  Value range: [format %.3f $min_val] - [format %.3f $max_val]"
        puts "  Coloring by atom..."

        # Create or update representation
        if {$current_rep ne "" && [mol repindex $molid $current_rep] != -1} {
            mol delrep $current_rep $molid
        }

        set repid [molinfo $molid get numreps]
        mol color User
        mol representation NewCartoon
        mol selection $seltext
        mol addrep $molid

        # Set color scale
        mol scaleminmax $molid $repid $min_val $max_val

        set current_rep $repid

        puts "  Structure colored by per-atom values (representation $repid)"
        return $repid
    }

    # Reset to default coloring
    proc reset_coloring {molid} {
        variable current_rep

        if {$current_rep ne "" && [mol repindex $molid $current_rep] != -1} {
            mol delrep $current_rep $molid
            set current_rep ""
            puts "Coloring representation removed"
        } else {
            puts "No coloring representation to remove"
        }
    }

    # Color by frame RMSD (show per-atom deviation for specific frame)
    proc color_by_frame_rmsd {molid frame refframe {selection "protein"}} {
        # Calculate per-atom RMSD for a specific frame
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

        puts "Coloring frame $frame by RMSD from frame $refframe"
        return [color_by_atom_values $molid $selection $displacements "BWR" "" ""]
    }

    # Color by domain using different colors
    proc color_by_domain {molid domain_selections} {
        # domain_selections is a dict: {domain1 "selection1" domain2 "selection2" ...}
        # Each domain gets a different color

        variable current_rep

        # Remove old representation if exists
        if {$current_rep ne "" && [mol repindex $molid $current_rep] != -1} {
            mol delrep $current_rep $molid
        }

        set colors {red blue green yellow orange purple cyan magenta}
        set color_index 0

        dict for {domain_name sel_string} $domain_selections {
            set color [lindex $colors $color_index]

            set repid [molinfo $molid get numreps]
            mol color ColorID $color_index
            mol representation NewCartoon
            mol selection $sel_string
            mol addrep $molid

            puts "  Domain $domain_name: $color (representation $repid)"

            incr color_index
            if {$color_index >= [llength $colors]} {
                set color_index 0
            }
        }

        puts "Colored [dict size $domain_selections] domains"
    }

    # Get current coloring representation ID
    proc get_current_rep {} {
        variable current_rep
        return $current_rep
    }

    # Update coloring with new min/max values
    proc update_scale {molid min_val max_val} {
        variable current_rep

        if {$current_rep eq "" || [mol repindex $molid $current_rep] == -1} {
            error "No active coloring representation"
        }

        mol scaleminmax $molid $current_rep $min_val $max_val
        puts "Updated color scale: [format %.3f $min_val] - [format %.3f $max_val]"
    }

    # Color all selected molecules by their per-frame RMSD values
    # Values are normalized to 0-1024 (VMD's color range) for user field
    # Values are normalized to 0-1 for user2 field (used for thickness)
    # Uses the plot's current min/max for normalization
    proc color_by_rmsd {} {
        set selection [::RMSDTK::Config::get activeSelection]

        # Configure thickness modulation
        configure_thickness_modulation

        # Check for multi-molecule data first
        set multi_data [::RMSDTK::Data::retrieve multi_rmsd]

        if {[dict size $multi_data] > 0} {
            # Multi-molecule mode
            return [color_multi_molecules_by_rmsd $multi_data $selection]
        }

        # Single molecule mode - use top molecule
        set rmsd_data [::RMSDTK::Data::retrieve rmsd]
        if {[llength $rmsd_data] == 0} {
            error "No RMSD data available. Calculate RMSD first."
        }

        set molid [molinfo top]
        return [color_single_molecule_by_rmsd $molid $rmsd_data $selection]
    }

    # Color multiple molecules by their RMSD data
    proc color_multi_molecules_by_rmsd {multi_data selection} {
        # First, find global min/max across all molecules for consistent coloring
        set all_values {}
        dict for {molid mol_data} $multi_data {
            if {[dict exists $mol_data values]} {
                set all_values [concat $all_values [dict get $mol_data values]]
            }
        }

        if {[llength $all_values] == 0} {
            error "No RMSD values found in multi-molecule data"
        }

        set global_min [::RMSDTK::Math::find_min $all_values]
        set global_max [::RMSDTK::Math::find_max $all_values]

        puts "Coloring [dict size $multi_data] molecules by RMSD..."
        puts "  Global RMSD range: [format %.3f $global_min] - [format %.3f $global_max] Å"

        set colored_count 0

        dict for {molid mol_data} $multi_data {
            if {![dict exists $mol_data values]} continue
            if {$molid ni [molinfo list]} continue

            set rmsd_values [dict get $mol_data values]
            set mol_name [dict get $mol_data name]

            # Get frame list if available, otherwise use trajectory settings
            if {[dict exists $mol_data frames]} {
                set frames [dict get $mol_data frames]
            } else {
                # Generate frame list from settings
                set start [::RMSDTK::Config::get trajectoryStart]
                set end [::RMSDTK::Config::get trajectoryEnd]
                set step [::RMSDTK::Config::get trajectoryStep]
                set nframes [molinfo $molid get numframes]
                if {$end < 0 || $end >= $nframes} {
                    set end [expr {$nframes - 1}]
                }
                set frames {}
                for {set f $start} {$f <= $end} {incr f $step} {
                    lappend frames $f
                }
            }

            # Set user field for each frame with normalized values
            set frame_count [apply_rmsd_to_user_field $molid $selection $frames $rmsd_values $global_min $global_max]

            puts "  Molecule $molid ($mol_name): $frame_count frames colored"
            incr colored_count
        }

        puts "Colored $colored_count molecules by RMSD"
        return [dict create molecules $colored_count min $global_min max $global_max]
    }

    # Color a single molecule by RMSD data
    proc color_single_molecule_by_rmsd {molid rmsd_data selection} {
        set min_val [::RMSDTK::Math::find_min $rmsd_data]
        set max_val [::RMSDTK::Math::find_max $rmsd_data]

        puts "Coloring molecule $molid by RMSD..."
        puts "  RMSD range: [format %.3f $min_val] - [format %.3f $max_val] Å"

        # Generate frame list from settings
        set start [::RMSDTK::Config::get trajectoryStart]
        set end [::RMSDTK::Config::get trajectoryEnd]
        set step [::RMSDTK::Config::get trajectoryStep]
        set nframes [molinfo $molid get numframes]

        if {$end < 0 || $end >= $nframes} {
            set end [expr {$nframes - 1}]
        }

        set frames {}
        for {set f $start} {$f <= $end} {incr f $step} {
            lappend frames $f
        }

        # Apply normalized values to user field
        set frame_count [apply_rmsd_to_user_field $molid $selection $frames $rmsd_data $min_val $max_val]

        puts "  $frame_count frames colored"
        return [dict create molecules 1 min $min_val max $max_val frames $frame_count]
    }

    # Apply RMSD values to user fields, normalized to 0-1024 (user) and 0-100 (user2)
    proc apply_rmsd_to_user_field {molid selection frames rmsd_values min_val max_val} {
        set range [expr {$max_val - $min_val}]
        if {$range <= 0} {
            set range 1.0  ;# Prevent division by zero
        }

        set nframes [molinfo $molid get numframes]
        set frame_count 0

        # Create selection once, update frame in loop
        set sel [atomselect $molid $selection]

        foreach frame $frames rmsd_value $rmsd_values {
            if {$frame eq "" || $rmsd_value eq ""} continue
            if {$frame >= $nframes} continue

            # Normalize to 0-1 range (base)
            set norm_01 [expr {($rmsd_value - $min_val) / $range}]
            if {$norm_01 < 0} {set norm_01 0}
            if {$norm_01 > 1} {set norm_01 1}

            # Scale to 0-1024 range (for user - color)
            set norm_1024 [expr {$norm_01 * 1024.0}]

            # Scale to 0-100 range (for user2 - thickness)
            set norm_100 [expr {$norm_01 * 100.0}]

            # Update frame and set values
            $sel frame $frame
            $sel set user $norm_1024
            $sel set user2 $norm_100

            incr frame_count
        }

        $sel delete
        return $frame_count
    }

    # Get RMSD range from current data (single or multi-molecule)
    proc get_rmsd_range {} {
        # Check multi-molecule data first
        set multi_data [::RMSDTK::Data::retrieve multi_rmsd]
        if {[dict size $multi_data] > 0} {
            set all_values {}
            dict for {molid mol_data} $multi_data {
                if {[dict exists $mol_data values]} {
                    set all_values [concat $all_values [dict get $mol_data values]]
                }
            }
            if {[llength $all_values] > 0} {
                return [dict create \
                    min [::RMSDTK::Math::find_min $all_values] \
                    max [::RMSDTK::Math::find_max $all_values]]
            }
        }

        # Fall back to single molecule data
        set rmsd_data [::RMSDTK::Data::retrieve rmsd]
        if {[llength $rmsd_data] == 0} {
            return [dict create min 0.0 max 1.0]
        }
        return [dict create \
            min [::RMSDTK::Math::find_min $rmsd_data] \
            max [::RMSDTK::Math::find_max $rmsd_data]]
    }

    ############################################################################
    # Field Mapping Functions - Map analysis values to specific VMD fields
    ############################################################################

    # Map RMSD values to a specific user field (user, user2, user3, user4)
    # RMSD is per-frame, so values are set per-frame
    proc map_rmsd_to_field {target_field} {
        set selection [::RMSDTK::Config::get activeSelection]

        # Validate target field
        if {$target_field ni {user user2 user3 user4}} {
            error "Invalid target field: $target_field. Must be user, user2, user3, or user4."
        }

        # Configure modulation environment variable for the target field
        configure_modulation_for_field $target_field

        # Check if using custom range
        set use_custom [::RMSDTK::Config::get colorRangeUseCustom]
        if {$use_custom} {
            set custom_min [::RMSDTK::Config::get colorRangeMin]
            set custom_max [::RMSDTK::Config::get colorRangeMax]
        } else {
            set custom_min ""
            set custom_max ""
        }

        # Check for multi-molecule data first
        set multi_data [::RMSDTK::Data::retrieve multi_rmsd]

        if {[dict size $multi_data] > 0} {
            return [map_multi_rmsd_to_field $multi_data $selection $target_field $custom_min $custom_max]
        }

        # Single molecule mode
        set rmsd_data [::RMSDTK::Data::retrieve rmsd]
        if {[llength $rmsd_data] == 0} {
            error "No RMSD data available. Calculate RMSD first."
        }

        set molid [molinfo top]
        return [map_single_rmsd_to_field $molid $rmsd_data $selection $target_field $custom_min $custom_max]
    }

    # Map multi-molecule RMSD data to specified field
    proc map_multi_rmsd_to_field {multi_data selection target_field custom_min custom_max} {
        # Find global min/max for consistent scaling
        set all_values {}
        dict for {molid mol_data} $multi_data {
            if {[dict exists $mol_data values]} {
                set all_values [concat $all_values [dict get $mol_data values]]
            }
        }

        if {[llength $all_values] == 0} {
            error "No RMSD values found in multi-molecule data"
        }

        set global_min [::RMSDTK::Math::find_min $all_values]
        set global_max [::RMSDTK::Math::find_max $all_values]

        # Use custom range if provided
        if {$custom_min ne "" && $custom_max ne ""} {
            set global_min $custom_min
            set global_max $custom_max
            puts "Mapping RMSD to $target_field for [dict size $multi_data] molecules (custom range)..."
        } else {
            puts "Mapping RMSD to $target_field for [dict size $multi_data] molecules..."
        }
        puts "  Range: [format %.3f $global_min] - [format %.3f $global_max] Å"

        set colored_count 0

        dict for {molid mol_data} $multi_data {
            if {![dict exists $mol_data values]} continue
            if {$molid ni [molinfo list]} continue

            set rmsd_values [dict get $mol_data values]
            set mol_name [dict get $mol_data name]

            # Get frame list
            if {[dict exists $mol_data frames]} {
                set frames [dict get $mol_data frames]
            } else {
                set start [::RMSDTK::Config::get trajectoryStart]
                set end [::RMSDTK::Config::get trajectoryEnd]
                set step [::RMSDTK::Config::get trajectoryStep]
                set nframes [molinfo $molid get numframes]
                if {$end < 0 || $end >= $nframes} {
                    set end [expr {$nframes - 1}]
                }
                set frames {}
                for {set f $start} {$f <= $end} {incr f $step} {
                    lappend frames $f
                }
            }

            set frame_count [apply_values_to_field_perframe $molid $selection $frames $rmsd_values $global_min $global_max $target_field]
            puts "  Molecule $molid ($mol_name): $frame_count frames"
            incr colored_count
        }

        puts "Mapped RMSD to $target_field for $colored_count molecules"
        return [dict create molecules $colored_count min $global_min max $global_max]
    }

    # Map single molecule RMSD data to specified field
    proc map_single_rmsd_to_field {molid rmsd_data selection target_field custom_min custom_max} {
        set min_val [::RMSDTK::Math::find_min $rmsd_data]
        set max_val [::RMSDTK::Math::find_max $rmsd_data]

        # Use custom range if provided
        if {$custom_min ne "" && $custom_max ne ""} {
            set min_val $custom_min
            set max_val $custom_max
            puts "Mapping RMSD to $target_field for molecule $molid (custom range)..."
        } else {
            puts "Mapping RMSD to $target_field for molecule $molid..."
        }
        puts "  Range: [format %.3f $min_val] - [format %.3f $max_val] Å"

        # Generate frame list from settings
        set start [::RMSDTK::Config::get trajectoryStart]
        set end [::RMSDTK::Config::get trajectoryEnd]
        set step [::RMSDTK::Config::get trajectoryStep]
        set nframes [molinfo $molid get numframes]

        if {$end < 0 || $end >= $nframes} {
            set end [expr {$nframes - 1}]
        }

        set frames {}
        for {set f $start} {$f <= $end} {incr f $step} {
            lappend frames $f
        }

        set frame_count [apply_values_to_field_perframe $molid $selection $frames $rmsd_data $min_val $max_val $target_field]
        puts "  $frame_count frames mapped"
        return [dict create molecules 1 min $min_val max $max_val frames $frame_count]
    }

    # Apply values to a specific field for each frame (for per-frame data like RMSD)
    proc apply_values_to_field_perframe {molid selection frames values min_val max_val target_field} {
        set range [expr {$max_val - $min_val}]
        if {$range <= 0} {
            set range 1.0
        }

        set nframes [molinfo $molid get numframes]
        set frame_count 0

        # Create selection once, update frame in loop
        set sel [atomselect $molid $selection]

        foreach frame $frames value $values {
            if {$frame eq "" || $value eq ""} continue
            if {$frame >= $nframes} continue

            # Normalize to 0-1 range
            set norm_01 [expr {($value - $min_val) / $range}]
            if {$norm_01 < 0} {set norm_01 0}
            if {$norm_01 > 1} {set norm_01 1}

            # Scale to appropriate range based on field type
            # user fields use 0-1024 for VMD's color scale
            set scaled_value [expr {$norm_01 * 1024.0}]

            # Update frame and set value
            $sel frame $frame
            $sel set $target_field $scaled_value

            incr frame_count
        }

        $sel delete
        return $frame_count
    }

    # Map RMSF values to a specific field (beta, occupancy, or charge)
    # RMSF is per-residue and constant across trajectory
    proc map_rmsf_to_field {target_field} {
        set selection [::RMSDTK::Config::get activeSelection]

        # Validate target field
        if {$target_field ni {beta occupancy charge}} {
            error "Invalid target field: $target_field. Must be beta, occupancy, or charge."
        }

        # Configure modulation environment variable for the target field
        configure_modulation_for_field $target_field

        # Check if using custom range
        set use_custom [::RMSDTK::Config::get colorRangeUseCustom]
        if {$use_custom} {
            set custom_min [::RMSDTK::Config::get colorRangeMin]
            set custom_max [::RMSDTK::Config::get colorRangeMax]
        } else {
            set custom_min ""
            set custom_max ""
        }

        # Check for multi-molecule data first
        set multi_data [::RMSDTK::Data::retrieve multi_rmsf]

        if {[dict size $multi_data] > 0} {
            return [map_multi_rmsf_to_field $multi_data $selection $target_field $custom_min $custom_max]
        }

        # Single molecule mode
        set rmsf_data [::RMSDTK::Data::retrieve rmsf]
        if {[llength $rmsf_data] == 0} {
            error "No RMSF data available. Calculate RMSF first."
        }

        set molid [molinfo top]
        return [map_single_rmsf_to_field $molid $rmsf_data $selection $target_field $custom_min $custom_max]
    }

    # Map multi-molecule RMSF data to specified field
    proc map_multi_rmsf_to_field {multi_data selection target_field custom_min custom_max} {
        # Find global min/max for consistent scaling
        set all_values {}
        dict for {molid mol_data} $multi_data {
            if {[dict exists $mol_data values]} {
                set all_values [concat $all_values [dict get $mol_data values]]
            }
        }

        if {[llength $all_values] == 0} {
            error "No RMSF values found in multi-molecule data"
        }

        set global_min [::RMSDTK::Math::find_min $all_values]
        set global_max [::RMSDTK::Math::find_max $all_values]

        # Use custom range if provided
        if {$custom_min ne "" && $custom_max ne ""} {
            set global_min $custom_min
            set global_max $custom_max
            puts "Mapping RMSF to $target_field for [dict size $multi_data] molecules (custom range)..."
        } else {
            puts "Mapping RMSF to $target_field for [dict size $multi_data] molecules..."
        }
        puts "  Range: [format %.3f $global_min] - [format %.3f $global_max] Å"

        set colored_count 0

        dict for {molid mol_data} $multi_data {
            if {![dict exists $mol_data values]} continue
            if {$molid ni [molinfo list]} continue

            set rmsf_values [dict get $mol_data values]
            set mol_name [dict get $mol_data name]

            # Get residue list
            if {[dict exists $mol_data residues]} {
                set residues [dict get $mol_data residues]
            } else {
                set sel [atomselect $molid $selection]
                set residues [lsort -unique -integer [$sel get residue]]
                $sel delete
            }

            set res_count [apply_values_to_field_static $molid $selection $residues $rmsf_values $global_min $global_max $target_field]
            puts "  Molecule $molid ($mol_name): $res_count residues"
            incr colored_count
        }

        puts "Mapped RMSF to $target_field for $colored_count molecules"
        return [dict create molecules $colored_count min $global_min max $global_max]
    }

    # Map single molecule RMSF data to specified field
    proc map_single_rmsf_to_field {molid rmsf_data selection target_field custom_min custom_max} {
        set min_val [::RMSDTK::Math::find_min $rmsf_data]
        set max_val [::RMSDTK::Math::find_max $rmsf_data]

        # Use custom range if provided
        if {$custom_min ne "" && $custom_max ne ""} {
            set min_val $custom_min
            set max_val $custom_max
            puts "Mapping RMSF to $target_field for molecule $molid (custom range)..."
        } else {
            puts "Mapping RMSF to $target_field for molecule $molid..."
        }
        puts "  Range: [format %.3f $min_val] - [format %.3f $max_val] Å"

        # Get residues from selection
        set sel [atomselect $molid $selection]
        set residues [lsort -unique -integer [$sel get residue]]
        $sel delete

        set res_count [apply_values_to_field_static $molid $selection $residues $rmsf_data $min_val $max_val $target_field]
        puts "  $res_count residues mapped"
        return [dict create molecules 1 min $min_val max $max_val residues $res_count]
    }

    # Apply values to a static field (beta, occupancy, charge, or user) for all residues
    # Values are the same for all frames (for per-residue data like RMSF)
    proc apply_values_to_field_static {molid selection residues values min_val max_val target_field} {
        set range [expr {$max_val - $min_val}]
        if {$range <= 0} {
            set range 1.0
        }

        set res_count 0

        foreach residue $residues value $values {
            if {$residue eq "" || $value eq ""} continue

            # Normalize to 0-1 range
            set norm_01 [expr {($value - $min_val) / $range}]
            if {$norm_01 < 0} {set norm_01 0}
            if {$norm_01 > 1} {set norm_01 1}

            # Scale based on field type
            switch $target_field {
                "beta" {
                    # B-factor: typically 0-100 range, we use actual RMSF values
                    set scaled_value $value
                }
                "occupancy" {
                    # Occupancy: 0-1 range
                    set scaled_value $norm_01
                }
                "charge" {
                    # Charge: typically -1 to 1, we map 0-1 normalized
                    set scaled_value $norm_01
                }
            }

            # Set field for all atoms in this residue (applies to all frames for static fields)
            set sel [atomselect $molid "residue $residue"]
            $sel set $target_field $scaled_value
            $sel delete

            incr res_count
        }

        return $res_count
    }

    ############################################################################
    # wRMSD Coloring Functions - Map windowed RMSF values to VMD fields
    ############################################################################

    # Parse window label to get frame range
    # Supports multiple formats:
    #   - "Window_N" (wRMSD format) - calculates range from index and windowStep
    #   - "Window N (frames X-Y)" (Heatmap format) - parses frame range directly
    #   - "X-Y" (simple range format)
    proc parse_window_range {window_label {window_index -1}} {
        # Try wRMSD format: "Window_N"
        if {[regexp {^Window_(\d+)$} $window_label -> idx]} {
            set step [::RMSDTK::Config::get windowStep]
            set start_frame [expr {$idx * $step}]
            set end_frame [expr {$start_frame + $step - 1}]
            return [list $start_frame $end_frame]
        }

        # Try Heatmap format: "Window N (frames X-Y)"
        if {[regexp {frames\s+(\d+)-(\d+)} $window_label -> start_frame end_frame]} {
            return [list $start_frame $end_frame]
        }

        # Try simple range format: "X-Y"
        if {[regexp {^(\d+)-(\d+)$} $window_label -> start_frame end_frame]} {
            return [list $start_frame $end_frame]
        }

        # If we have a window index, calculate from that
        if {$window_index >= 0} {
            set step [::RMSDTK::Config::get windowStep]
            set start_frame [expr {$window_index * $step}]
            set end_frame [expr {$start_frame + $step - 1}]
            return [list $start_frame $end_frame]
        }

        # If parsing fails, return empty
        return {}
    }

    # Map a specific wRMSD window's values to Beta field (static, like RMSF)
    proc map_wrmsd_window_to_beta {window_label} {
        set selection [::RMSDTK::Config::get activeSelection]

        # Configure modulation environment variable for beta field
        configure_modulation_for_field "beta"

        # Get wRMSD data
        set wrmsd_data [::RMSDTK::Data::retrieve wrmsd]
        set windows [::RMSDTK::Data::retrieve wrmsd_windows]
        set residues [::RMSDTK::Data::retrieve residues]

        if {[llength $wrmsd_data] == 0} {
            error "No wRMSD data available. Calculate wRMSD first."
        }

        # Find the window index
        set window_index [lsearch -exact $windows $window_label]
        if {$window_index < 0} {
            error "Window '$window_label' not found in wRMSD data."
        }

        # Get the RMSF values for this window
        set window_values [lindex $wrmsd_data $window_index]

        if {[llength $window_values] == 0} {
            error "No data for window '$window_label'."
        }

        # Find min/max for this window
        set min_val [::RMSDTK::Math::find_min $window_values]
        set max_val [::RMSDTK::Math::find_max $window_values]

        puts "Mapping wRMSD window '$window_label' to Beta..."
        puts "  Range: [format %.3f $min_val] - [format %.3f $max_val] Å"

        # Apply to top molecule (single molecule mode for now)
        set molid [molinfo top]
        set res_count [apply_values_to_field_static $molid $selection $residues $window_values $min_val $max_val "beta"]

        puts "  $res_count residues mapped"
        return [dict create molecules 1 min $min_val max $max_val residues $res_count window $window_label]
    }

    # Map wRMSD values to a user field (per-frame based on windows)
    # Each window's values are applied to the frames within that window's range
    proc map_wrmsd_to_field {target_field} {
        set selection [::RMSDTK::Config::get activeSelection]

        # Validate target field
        if {$target_field ni {user user2 user3 user4}} {
            error "Invalid target field: $target_field. Must be user, user2, user3, or user4."
        }

        # Configure modulation environment variable for the target field
        configure_modulation_for_field $target_field

        # Get wRMSD data
        set wrmsd_data [::RMSDTK::Data::retrieve wrmsd]
        set windows [::RMSDTK::Data::retrieve wrmsd_windows]
        set residues [::RMSDTK::Data::retrieve residues]

        if {[llength $wrmsd_data] == 0} {
            error "No wRMSD data available. Calculate wRMSD first."
        }

        # Find global min/max across all windows for consistent coloring
        set all_values {}
        foreach window_data $wrmsd_data {
            set all_values [concat $all_values $window_data]
        }
        set global_min [::RMSDTK::Math::find_min $all_values]
        set global_max [::RMSDTK::Math::find_max $all_values]

        puts "Mapping wRMSD to $target_field (per-frame by window)..."
        puts "  Global range: [format %.3f $global_min] - [format %.3f $global_max] Å"
        puts "  Windows: [llength $windows]"

        # Build window-to-frame mapping
        # Parse each window label to get frame ranges
        set window_ranges {}
        set idx 0
        foreach window_label $windows {
            set range [parse_window_range $window_label $idx]
            if {[llength $range] == 2} {
                lappend window_ranges $range
            } else {
                puts "  Warning: Could not parse window label '$window_label'"
                lappend window_ranges {-1 -1}
            }
            incr idx
        }

        # Apply to top molecule
        set molid [molinfo top]
        set nframes [molinfo $molid get numframes]

        set range [expr {$global_max - $global_min}]
        if {$range <= 0} {
            set range 1.0
        }

        set frames_colored 0

        # Pre-create selections for each residue (optimization: avoid repeated atomselect)
        set residue_sels {}
        foreach residue $residues {
            if {$residue eq ""} {
                lappend residue_sels ""
            } else {
                lappend residue_sels [atomselect $molid "residue $residue"]
            }
        }

        # For each frame, find the appropriate window and apply its values
        for {set frame 0} {$frame < $nframes} {incr frame} {
            # Find which window this frame belongs to
            set window_index [find_window_for_frame $frame $window_ranges]

            if {$window_index < 0} {
                # Frame not covered by any window - skip or use nearest
                continue
            }

            # Get the RMSF values for this window
            set window_values [lindex $wrmsd_data $window_index]

            # Set values for this frame using pre-created selections
            foreach sel $residue_sels value $window_values {
                if {$sel eq "" || $value eq ""} continue

                # Normalize to 0-1 range
                set norm_01 [expr {($value - $global_min) / $range}]
                if {$norm_01 < 0} {set norm_01 0}
                if {$norm_01 > 1} {set norm_01 1}

                # Scale to 0-1024 for VMD color scale
                set scaled_value [expr {$norm_01 * 1024.0}]

                # Update frame and set value
                $sel frame $frame
                $sel set $target_field $scaled_value
            }

            incr frames_colored
        }

        # Cleanup selections
        foreach sel $residue_sels {
            if {$sel ne ""} {
                $sel delete
            }
        }

        puts "  $frames_colored frames colored"
        return [dict create molecules 1 min $global_min max $global_max frames $frames_colored]
    }

    # Find which window covers a given frame
    # Returns window index, or -1 if frame is not covered
    # Strategy: Use the window whose start frame is <= current frame (latest such window)
    proc find_window_for_frame {frame window_ranges} {
        set best_index -1
        set best_start -1

        set idx 0
        foreach range $window_ranges {
            lassign $range start_frame end_frame
            if {$start_frame < 0} {
                incr idx
                continue
            }

            # Check if frame is within this window's range
            if {$frame >= $start_frame && $frame <= $end_frame} {
                # Prefer the window with the latest start frame (most specific)
                if {$start_frame > $best_start} {
                    set best_start $start_frame
                    set best_index $idx
                }
            }
            incr idx
        }

        # If no window contains the frame, find the nearest one
        if {$best_index < 0} {
            set min_distance 999999
            set idx 0
            foreach range $window_ranges {
                lassign $range start_frame end_frame
                if {$start_frame < 0} {
                    incr idx
                    continue
                }

                # Calculate distance to window
                if {$frame < $start_frame} {
                    set dist [expr {$start_frame - $frame}]
                } elseif {$frame > $end_frame} {
                    set dist [expr {$frame - $end_frame}]
                } else {
                    set dist 0
                }

                if {$dist < $min_distance} {
                    set min_distance $dist
                    set best_index $idx
                }
                incr idx
            }
        }

        return $best_index
    }

    ############################################################################
    # Heatmap Coloring Functions - Same structure as wRMSD
    ############################################################################

    # Map a specific Heatmap window's values to Beta field (static)
    proc map_heatmap_window_to_beta {window_label} {
        set selection [::RMSDTK::Config::get activeSelection]

        # Configure modulation environment variable for beta field
        configure_modulation_for_field "beta"

        # Get Heatmap data
        set heatmap_data [::RMSDTK::Data::retrieve heatmap_data]
        set windows [::RMSDTK::Data::retrieve heatmap_windows]
        set residues [::RMSDTK::Data::retrieve residues]

        if {[llength $heatmap_data] == 0} {
            error "No Heatmap data available. Calculate Heatmap first."
        }

        # Find the window index
        set window_index [lsearch -exact $windows $window_label]
        if {$window_index < 0} {
            error "Window '$window_label' not found in Heatmap data."
        }

        # Get the RMSF values for this window
        set window_values [lindex $heatmap_data $window_index]

        if {[llength $window_values] == 0} {
            error "No data for window '$window_label'."
        }

        # Find min/max for this window
        set min_val [::RMSDTK::Math::find_min $window_values]
        set max_val [::RMSDTK::Math::find_max $window_values]

        puts "Mapping Heatmap window '$window_label' to Beta..."
        puts "  Range: [format %.3f $min_val] - [format %.3f $max_val] Å"

        # Apply to top molecule
        set molid [molinfo top]
        set res_count [apply_values_to_field_static $molid $selection $residues $window_values $min_val $max_val "beta"]

        puts "  $res_count residues mapped"
        return [dict create molecules 1 min $min_val max $max_val residues $res_count window $window_label]
    }

    # Map Heatmap values to a user field (per-frame based on windows)
    proc map_heatmap_to_field {target_field} {
        set selection [::RMSDTK::Config::get activeSelection]

        # Validate target field
        if {$target_field ni {user user2 user3 user4}} {
            error "Invalid target field: $target_field. Must be user, user2, user3, or user4."
        }

        # Configure modulation environment variable for the target field
        configure_modulation_for_field $target_field

        # Get Heatmap data
        set heatmap_data [::RMSDTK::Data::retrieve heatmap_data]
        set windows [::RMSDTK::Data::retrieve heatmap_windows]
        set residues [::RMSDTK::Data::retrieve residues]

        if {[llength $heatmap_data] == 0} {
            error "No Heatmap data available. Calculate Heatmap first."
        }

        # Find global min/max across all windows for consistent coloring
        set all_values {}
        foreach window_data $heatmap_data {
            set all_values [concat $all_values $window_data]
        }
        set global_min [::RMSDTK::Math::find_min $all_values]
        set global_max [::RMSDTK::Math::find_max $all_values]

        puts "Mapping Heatmap to $target_field (per-frame by window)..."
        puts "  Global range: [format %.3f $global_min] - [format %.3f $global_max] Å"
        puts "  Windows: [llength $windows]"

        # Build window-to-frame mapping
        set window_ranges {}
        set idx 0
        foreach window_label $windows {
            set range [parse_window_range $window_label $idx]
            if {[llength $range] == 2} {
                lappend window_ranges $range
            } else {
                puts "  Warning: Could not parse window label '$window_label'"
                lappend window_ranges {-1 -1}
            }
            incr idx
        }

        # Apply to top molecule
        set molid [molinfo top]
        set nframes [molinfo $molid get numframes]

        set range [expr {$global_max - $global_min}]
        if {$range <= 0} {
            set range 1.0
        }

        set frames_colored 0

        # Pre-create selections for each residue (optimization: avoid repeated atomselect)
        set residue_sels {}
        foreach residue $residues {
            if {$residue eq ""} {
                lappend residue_sels ""
            } else {
                lappend residue_sels [atomselect $molid "residue $residue"]
            }
        }

        # For each frame, find the appropriate window and apply its values
        for {set frame 0} {$frame < $nframes} {incr frame} {
            set window_index [find_window_for_frame $frame $window_ranges]

            if {$window_index < 0} {
                continue
            }

            set window_values [lindex $heatmap_data $window_index]

            # Set values for this frame using pre-created selections
            foreach sel $residue_sels value $window_values {
                if {$sel eq "" || $value eq ""} continue

                set norm_01 [expr {($value - $global_min) / $range}]
                if {$norm_01 < 0} {set norm_01 0}
                if {$norm_01 > 1} {set norm_01 1}

                # Scale: user to 0-10, user2/user3/user4 to 0-1024
                if {$target_field eq "user"} {
                    set scaled_value [expr {$norm_01 * 10.0}]
                } else {
                    set scaled_value [expr {$norm_01 * 1024.0}]
                }

                # Update frame and set value
                $sel frame $frame
                $sel set $target_field $scaled_value
            }

            incr frames_colored
        }

        # Cleanup selections
        foreach sel $residue_sels {
            if {$sel ne ""} {
                $sel delete
            }
        }

        puts "  $frames_colored frames colored"
        return [dict create molecules 1 min $global_min max $global_max frames $frames_colored]
    }
}
