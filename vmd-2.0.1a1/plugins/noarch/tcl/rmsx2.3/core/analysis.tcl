################################################################################
# Core Analysis Module - Updated for simplified frame tracking
################################################################################

namespace eval ::RMSDTK::Analysis {
    proc calculate_rmsd {} {
        # Get the actual reference frame at analysis time
        set refFrame [::RMSDTK::Input::get_actual_ref_frame]
        set selString [::RMSDTK::Config::get activeSelection]

        puts "selString: $selString"
        puts "Running RMSD analysis with reference frame: $refFrame"

        set ref [atomselect top $selString frame $refFrame]
        set sel [atomselect top $selString]

        # Use try/finally to ensure atomselect objects are always deleted
        try {
            set nframes [::RMSDTK::Trajectory::get_frame_count]
            set start   [::RMSDTK::Config::get trajectoryStart]
            set end     [::RMSDTK::Config::get trajectoryEnd]
            set step    [::RMSDTK::Config::get trajectoryStep]

            # Validate and clamp frame range to prevent out-of-bounds access
            if {$start < 0} { set start 0 }
            if {$end < 0 || $end >= $nframes} { set end [expr {$nframes - 1}] }
            if {$start > $end} {
                error "Invalid frame range: start ($start) > end ($end)"
            }

            puts "nframes: $nframes, start: $start, end: $end, step: $step"

            # Fit trajectory for the selected frames
            ::RMSDTK::Trajectory::fit start $start end $end step $step refFrame $refFrame

            set rmsdData {}

            # Use < nframes as additional safety check to prevent accessing invalid frames
            for {set i $start } {$i <= $end && $i < $nframes} {incr i $step} {
                $sel frame $i
                set rmsd_value [measure rmsd $sel $ref]
                lappend rmsdData $rmsd_value
            }

            ::RMSDTK::Data::store rmsd $rmsdData
            puts "RMSD calculation complete: [llength $rmsdData] values"

            return $rmsdData
        } finally {
            # Always cleanup atomselect objects to prevent memory leaks
            catch {$sel delete}
            catch {$ref delete}
        }
    }
    
    proc calculate_rmsf {{args ""}} {
        # Parse optional arguments
        set peratom 0
        if {[llength $args] > 0} {
            array set opts $args
            if {[info exists opts(-peratom)]} {
                set peratom $opts(-peratom)
            }
        }

        # Check config if not specified in args
        if {!$peratom && [catch {::RMSDTK::Config::get rmsfPerAtom} val] == 0} {
            set peratom $val
        }

        # Get the actual reference frame at analysis time
        set refFrame [::RMSDTK::Input::get_actual_ref_frame]

        if {$peratom} {
            puts "Running per-atom RMSF analysis with reference frame: $refFrame"
        } else {
            puts "Running per-residue RMSF analysis with reference frame: $refFrame"
        }

        set selString [::RMSDTK::Config::get activeSelection]
        set sel [atomselect top $selString]

        # Use try/finally to ensure atomselect objects are always deleted
        try {
            set nframes [::RMSDTK::Trajectory::get_frame_count]
            set start   [::RMSDTK::Config::get trajectoryStart]
            set end     [::RMSDTK::Config::get trajectoryEnd]
            set step    [::RMSDTK::Config::get trajectoryStep]

            # Validate and clamp frame range to prevent out-of-bounds access
            if {$start < 0} { set start 0 }
            if {$end < 0 || $end >= $nframes} { set end [expr {$nframes - 1}] }
            if {$start > $end} {
                error "Invalid frame range: start ($start) > end ($end)"
            }

            puts "RMSF start: $start, end: $end, step: $step"

            # Fit trajectory for the selected frames
            ::RMSDTK::Trajectory::fit start $start end $end step $step refFrame $refFrame

            # Calculate RMSF (per-atom or per-residue)
            if {$peratom} {
                set rmsfData [measure rmsf $sel first $start last $end step $step]
                ::RMSDTK::Data::store rmsf_type "atom"
                puts "Per-atom RMSF calculation complete: [llength $rmsfData] atom values"
            } else {
                set rmsfData [measure rmsfperresidue $sel first $start last $end step $step]
                ::RMSDTK::Data::store rmsf_type "residue"
                puts "Per-residue RMSF calculation complete: [llength $rmsfData] residue values"
            }

            ::RMSDTK::Data::store rmsf $rmsfData

            return $rmsfData
        } finally {
            # Always cleanup atomselect objects to prevent memory leaks
            catch {$sel delete}
        }
    }

    proc calculate_windowed_rmsf {} {
        # Get the actual reference frame at analysis time
        set refFrame [::RMSDTK::Input::get_actual_ref_frame]
        set step     [::RMSDTK::Config::get windowStep]
        set nframes  [::RMSDTK::Trajectory::get_frame_count]

        set selString [::RMSDTK::Config::get activeSelection]

        set sel [atomselect top $selString]

        # Use try/finally to ensure atomselect objects are always deleted
        try {
            puts "Running windowed RMSF analysis with initial reference frame: $refFrame"

            ::RMSDTK::Data::update_residues

            set rmsfData {}
            set rmsfWindows {}
            set windowIndex 0
            set lastFrame [expr {$nframes - $step}]

            for {set i 0} {$i <= $lastFrame} {incr i $step} {
                set end [expr {$i + $step}]
                if {$end >= $nframes} {
                    set end [expr {$nframes - 1}]
                }

                puts "Processing window $windowIndex: frames $i to $end"

                # For windowed analysis, use the start of each window as reference
                set windowRef $i

                # Fit trajectory window (step 1 to align every frame in the window)
                ::RMSDTK::Trajectory::fit start $i end $end step 1 refFrame $windowRef

                # Measure RMSF for this window
                set rmsf [measure rmsfperresidue $sel first $i last $end step 1]

                lappend rmsfData $rmsf
                lappend rmsfWindows "Window $windowIndex (frames $i-[expr {$end-1}])"

                incr windowIndex
            }

            ::RMSDTK::Data::store windowed_rmsf_data $rmsfData
            ::RMSDTK::Data::store windowed_rmsf_windows $rmsfWindows

            puts "Windowed RMSF calculation complete: [llength $rmsfData] windows"

            return $rmsfData
        } finally {
            # Always cleanup atomselect objects to prevent memory leaks
            catch {$sel delete}
        }
    }

    proc calculate_wrmsd {} {
        # Get the actual reference frame at analysis time (though not directly used in windowed analysis)
        set refFrame [::RMSDTK::Input::get_actual_ref_frame]
        set step [::RMSDTK::Config::get windowStep]
        set nframes [::RMSDTK::Trajectory::get_frame_count]

        set selString [::RMSDTK::Config::get activeSelection]

        set sel [atomselect top $selString]

        # Use try/finally to ensure atomselect objects are always deleted
        try {
            ::RMSDTK::Data::update_residues

            puts "Running wRMSD analysis"

            set wrmsdData {}
            set wrmsdWindows {}
            set windowIndex 0
            set lastFrame [expr {$nframes - $step}]

            for {set i 0} {$i <= $lastFrame} {incr i $step} {
                set end [expr {$i + $step}]

                if {$end >= $nframes} {
                    set end [expr {$nframes - 1}]
                }

                # Fit trajectory window using start of window as reference (step 1 to align every frame)
                ::RMSDTK::Trajectory::fit start $i end $end step 1 refFrame $i

                # Measure RMSF for this window
                set wrmsd_val [measure rmsfperresidue $sel first $i last $end step 1]

                lappend wrmsdData $wrmsd_val
                lappend wrmsdWindows "Window_$windowIndex"

                incr windowIndex
            }

            ::RMSDTK::Data::store wrmsd $wrmsdData
            ::RMSDTK::Data::store wrmsd_windows $wrmsdWindows

            puts "wRMSD calculation complete: [llength $wrmsdData] windows"

            return $wrmsdData
        } finally {
            # Always cleanup atomselect objects to prevent memory leaks
            catch {$sel delete}
        }
    }
    
    proc calculate_heatmap {} {
        # Get the actual reference frame at analysis time (though not directly used in windowed analysis)
        set refFrame [::RMSDTK::Input::get_actual_ref_frame]
        set step [::RMSDTK::Config::get windowStep]
        set nframes [::RMSDTK::Trajectory::get_frame_count]
        set selString [::RMSDTK::Config::get activeSelection]

        set sel [atomselect top $selString]

        # Use try/finally to ensure atomselect objects are always deleted
        try {
            puts "Running heatmap analysis"

            ::RMSDTK::Data::update_residues

            set heatmapData {}
            set heatmapWindows {}
            set lastFrame [expr {$nframes - $step}]

            set windowIndex 0
            for {set i 0} {$i <= $lastFrame} {incr i $step} {
                set end [expr {$i + $step}]
                if {$end >= $nframes} {
                    set end [expr {$nframes - 1}]
                }

                puts "Processing heatmap window: frames $i to $end"

                # Fit trajectory window using start of window as reference (step 1 to align every frame)
                ::RMSDTK::Trajectory::fit start $i end $end step 1 refFrame $i

                # Measure RMSF for this window
                set rmsf_val [measure rmsfperresidue $sel first $i last $end step 1]

                lappend heatmapData $rmsf_val
                lappend heatmapWindows "Window $windowIndex (frames $i-[expr {$end-1}])"

                incr windowIndex
            }

            ::RMSDTK::Data::store heatmap_data $heatmapData
            ::RMSDTK::Data::store heatmap_windows $heatmapWindows

            puts "Heatmap calculation complete: [llength $heatmapData] windows"

            return $heatmapData
        } finally {
            # Always cleanup atomselect objects to prevent memory leaks
            catch {$sel delete}
        }
    }

    #===========================================================================
    # Per-molecule analysis functions for multi-molecule caching
    #===========================================================================

    # Calculate wRMSD for a specific molecule (used in multi-molecule mode)
    proc calculate_wrmsd_for_mol {molid} {
        set step [::RMSDTK::Config::get windowStep]
        set nframes [molinfo $molid get numframes]
        set selString [::RMSDTK::Config::get activeSelection]

        set sel [atomselect $molid $selString]

        try {
            puts "Running wRMSD analysis for molecule $molid"

            # Get residue info for this molecule
            lassign [::RMSDTK::Data::update_residues_for_mol $molid] residues resinfo

            set wrmsdData {}
            set wrmsdWindows {}
            set windowIndex 0
            set lastFrame [expr {$nframes - $step}]

            for {set i 0} {$i <= $lastFrame} {incr i $step} {
                set end [expr {$i + $step}]

                if {$end >= $nframes} {
                    set end [expr {$nframes - 1}]
                }

                # Fit trajectory window using start of window as reference (step 1 to align every frame)
                ::RMSDTK::Trajectory::fit_mol $molid start $i end $end step 1 refFrame $i

                # Measure RMSF for this window
                set wrmsd_val [measure rmsfperresidue $sel first $i last $end step 1]

                lappend wrmsdData $wrmsd_val
                lappend wrmsdWindows "Window_$windowIndex"

                incr windowIndex
            }

            puts "wRMSD calculation complete for molecule $molid: [llength $wrmsdData] windows"

            return [list data $wrmsdData windows $wrmsdWindows residues $residues resinfo $resinfo]
        } finally {
            catch {$sel delete}
        }
    }

    # Calculate Heatmap for a specific molecule (used in multi-molecule mode)
    proc calculate_heatmap_for_mol {molid} {
        set step [::RMSDTK::Config::get windowStep]
        set nframes [molinfo $molid get numframes]
        set selString [::RMSDTK::Config::get activeSelection]

        set sel [atomselect $molid $selString]

        try {
            puts "Running heatmap analysis for molecule $molid"

            # Get residue info for this molecule
            lassign [::RMSDTK::Data::update_residues_for_mol $molid] residues resinfo

            set heatmapData {}
            set heatmapWindows {}
            set lastFrame [expr {$nframes - $step}]

            set windowIndex 0
            for {set i 0} {$i <= $lastFrame} {incr i $step} {
                set end [expr {$i + $step}]
                if {$end >= $nframes} {
                    set end [expr {$nframes - 1}]
                }

                puts "Processing heatmap window for mol $molid: frames $i to $end"

                # Fit trajectory window using start of window as reference (step 1 to align every frame)
                ::RMSDTK::Trajectory::fit_mol $molid start $i end $end step 1 refFrame $i

                # Measure RMSF for this window
                set rmsf_val [measure rmsfperresidue $sel first $i last $end step 1]

                lappend heatmapData $rmsf_val
                lappend heatmapWindows "Window $windowIndex (frames $i-[expr {$end-1}])"

                incr windowIndex
            }

            puts "Heatmap calculation complete for molecule $molid: [llength $heatmapData] windows"

            return [list data $heatmapData windows $heatmapWindows residues $residues resinfo $resinfo]
        } finally {
            catch {$sel delete}
        }
    }
}