################################################################################
# Test Fixture Generator
# Creates test molecules with known displacement patterns in VMD
#
# Displacement patterns (per frame f = 0..9):
#   Residue 1: no displacement (anchor)
#   Residue 2: x += f * 0.1
#   Residue 3: x += f * 0.2, y += f * 0.15
#
# This creates predictable, non-uniform motion that survives fitting
# (fitting removes global translation/rotation but not internal motion)
################################################################################

namespace eval ::TestFixtures {
    variable fixture_dir [file normalize [file dirname [info script]]]

    # Load small.pdb and add 9 more frames with known displacements
    # Returns molid
    proc create_small_trajectory {} {
        variable fixture_dir
        set pdb [file join $fixture_dir small.pdb]
        set molid [mol new $pdb waitfor all]

        # Get reference coordinates from frame 0
        set all [atomselect $molid all frame 0]
        set ref_coords [$all get {x y z}]
        set residues [$all get resid]
        $all delete

        # Add 9 more frames (total 10: frames 0-9)
        for {set f 1} {$f < 10} {incr f} {
            # Duplicate frame 0
            animate dup $molid

            set sel [atomselect $molid all frame $f]

            # Apply per-residue displacement
            set new_coords {}
            set idx 0
            foreach coord $ref_coords resid $residues {
                lassign $coord x y z
                switch $resid {
                    1 {
                        # Residue 1: anchor, no displacement
                    }
                    2 {
                        # Residue 2: moderate x displacement
                        set x [expr {$x + $f * 0.1}]
                    }
                    3 {
                        # Residue 3: larger x+y displacement
                        set x [expr {$x + $f * 0.2}]
                        set y [expr {$y + $f * 0.15}]
                    }
                }
                lappend new_coords [list $x $y $z]
                incr idx
            }

            $sel set {x y z} $new_coords
            $sel delete
        }

        puts "Created small trajectory: molid $molid, [molinfo $molid get numframes] frames, [molinfo $molid get numatoms] atoms"
        return $molid
    }

    # Load two_chain.pdb and add 9 more frames with per-chain displacement
    # Chain A: residues move moderately
    # Chain B: residues move more aggressively
    # Returns molid
    proc create_two_chain_trajectory {} {
        variable fixture_dir
        set pdb [file join $fixture_dir two_chain.pdb]
        set molid [mol new $pdb waitfor all]

        set all [atomselect $molid all frame 0]
        set ref_coords [$all get {x y z}]
        set chains [$all get chain]
        set resids [$all get resid]
        $all delete

        for {set f 1} {$f < 10} {incr f} {
            animate dup $molid

            set sel [atomselect $molid all frame $f]

            set new_coords {}
            foreach coord $ref_coords chain $chains resid $resids {
                lassign $coord x y z
                if {$chain eq "A"} {
                    # Chain A: moderate motion based on resid
                    set scale [expr {($resid - 1) * 0.05}]
                    set x [expr {$x + $f * $scale}]
                } else {
                    # Chain B: larger motion
                    set scale [expr {($resid - 4) * 0.1}]
                    set x [expr {$x + $f * $scale}]
                    set y [expr {$y + $f * $scale * 0.5}]
                }
                lappend new_coords [list $x $y $z]
            }

            $sel set {x y z} $new_coords
            $sel delete
        }

        puts "Created two-chain trajectory: molid $molid, [molinfo $molid get numframes] frames, [molinfo $molid get numatoms] atoms"
        return $molid
    }

    # Create a second copy of small trajectory for multi-molecule tests
    # Uses different displacement magnitudes
    proc create_small_trajectory_variant {} {
        variable fixture_dir
        set pdb [file join $fixture_dir small.pdb]
        set molid [mol new $pdb waitfor all]

        set all [atomselect $molid all frame 0]
        set ref_coords [$all get {x y z}]
        set residues [$all get resid]
        $all delete

        for {set f 1} {$f < 10} {incr f} {
            animate dup $molid

            set sel [atomselect $molid all frame $f]

            set new_coords {}
            foreach coord $ref_coords resid $residues {
                lassign $coord x y z
                switch $resid {
                    1 {
                        # Slight motion even for residue 1
                        set x [expr {$x + $f * 0.02}]
                    }
                    2 {
                        set x [expr {$x + $f * 0.15}]
                        set z [expr {$z + $f * 0.05}]
                    }
                    3 {
                        set x [expr {$x + $f * 0.3}]
                        set y [expr {$y + $f * 0.2}]
                    }
                }
                lappend new_coords [list $x $y $z]
            }

            $sel set {x y z} $new_coords
            $sel delete
        }

        puts "Created variant trajectory: molid $molid, [molinfo $molid get numframes] frames"
        return $molid
    }
}
