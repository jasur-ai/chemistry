################################################################################
# Trajectory Operations Module
################################################################################
# WARNING: The trajectory fitting operations in this module PERMANENTLY MODIFY
# the coordinates of the loaded molecule in VMD. These modifications cannot be
# undone. Running analyses multiple times will compound the transformations.
#
# If you need to preserve the original trajectory, save the molecule state
# before running analyses, or work with a copy of your trajectory file.
################################################################################

namespace eval ::RMSDTK::Trajectory {
    proc fit {args} {
        # One can optionally specify start, end, step, refFrame
        #
        # WARNING: This function permanently modifies the trajectory coordinates
        # in VMD. The transformation cannot be undone.

        # Check if alignment is enabled
        set do_align [::RMSDTK::Config::get alignBeforeCalculation]
        if {!$do_align} {
            puts "Alignment disabled, skipping trajectory fit"
            return 0
        }

        puts "Running trajectory fit..."

        set opts [dict create start 0 end -1 step 1 refFrame 0 alignSelection ""]

        if {[llength $args] > 0} {
            set userOpts [dict create {*}$args]
            set opts [dict merge $opts $userOpts]
        }

        set start [dict get $opts start]
        set end   [dict get $opts end]
        set step  [dict get $opts step]
        set refFrame [dict get $opts refFrame]
        set alignSelection [dict get $opts alignSelection]

        set nframes [molinfo top get numframes]
        if {$end == -1 || $end > $nframes} {
            set end $nframes
        }

        # Determine which selection to use for alignment
        if {$alignSelection eq ""} {
            # Check if separate alignment selection is enabled
            if {[catch {::RMSDTK::Config::get useSeparateAlignmentSelection} useSeparate] == 0 && $useSeparate} {
                set alignSelection [::RMSDTK::Config::get activeAlignmentSelection]
                puts "  Using separate alignment selection: $alignSelection"
            } else {
                set alignSelection [::RMSDTK::Config::get activeSelection]
                puts "  Using active selection for alignment: $alignSelection"
            }
        } else {
            puts "  Using specified alignment selection: $alignSelection"
        }

        set ref [atomselect top $alignSelection frame $refFrame]
        set sel [atomselect top $alignSelection]
        set sel_move [atomselect top all frame $refFrame]

        # Use try/finally to ensure atomselect objects are always deleted
        try {
            for {set i $start} {$i <= $end} {incr i $step} {
                $sel frame $i
                $sel_move frame $i
                set matrix [measure fit $sel $ref]
                $sel_move move $matrix
            }

            return [expr {$end - $start}]
        } finally {
            # Always cleanup atomselect objects to prevent memory leaks
            catch {$sel delete}
            catch {$sel_move delete}
            catch {$ref delete}
        }
    }


    # Fit trajectory for a specific molecule (used in multi-molecule mode)
    proc fit_mol {molid args} {
        # Check if alignment is enabled
        set do_align [::RMSDTK::Config::get alignBeforeCalculation]
        if {!$do_align} {
            puts "Alignment disabled, skipping trajectory fit for molecule $molid"
            return 0
        }

        set opts [dict create start 0 end -1 step 1 refFrame 0 alignSelection ""]

        if {[llength $args] > 0} {
            set userOpts [dict create {*}$args]
            set opts [dict merge $opts $userOpts]
        }

        set start [dict get $opts start]
        set end   [dict get $opts end]
        set step  [dict get $opts step]
        set refFrame [dict get $opts refFrame]
        set alignSelection [dict get $opts alignSelection]

        set nframes [molinfo $molid get numframes]
        if {$end == -1 || $end > $nframes} {
            set end $nframes
        }

        # Determine which selection to use for alignment
        if {$alignSelection eq ""} {
            if {[catch {::RMSDTK::Config::get useSeparateAlignmentSelection} useSeparate] == 0 && $useSeparate} {
                set alignSelection [::RMSDTK::Config::get activeAlignmentSelection]
            } else {
                set alignSelection [::RMSDTK::Config::get activeSelection]
            }
        }

        set ref [atomselect $molid $alignSelection frame $refFrame]
        set sel [atomselect $molid $alignSelection]
        set sel_move [atomselect $molid all frame $refFrame]

        try {
            for {set i $start} {$i <= $end} {incr i $step} {
                $sel frame $i
                $sel_move frame $i
                set matrix [measure fit $sel $ref]
                $sel_move move $matrix
            }

            return [expr {$end - $start}]
        } finally {
            catch {$sel delete}
            catch {$sel_move delete}
            catch {$ref delete}
        }
    }

    # REMOVE THESE FUNCTIONS FROM HERE
    proc get_frame_count {} {
        return [molinfo top get numframes]
    }

    proc get_residue_count {} {
        set selString [::RMSDTK::Config::get activeSelection]
        set sel [atomselect top $selString]

        # Use try/finally to ensure atomselect objects are always deleted
        try {
            set count [llength [lsort -unique [$sel get residue] ] ]
            return $count
        } finally {
            # Always cleanup atomselect objects to prevent memory leaks
            catch {$sel delete}
        }
    }
}
