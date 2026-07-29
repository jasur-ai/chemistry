################################################################################
# Mock VMD Layer
# Stubs for VMD commands so unit and integration tests can run without VMD
#
# Supports:
#   - Per-selection atom data (for $sel get {index resid chain ...})
#   - Per-frame configurable measure results (hbonds/contacts)
#   - Selection text matching for sub-selection creation
#   - Full atomselect object protocol (num, delete, text, frame, update, get)
################################################################################

namespace eval ::MockVMD {
    # Configurable mock state
    variable molecules
    array set molecules {}

    variable top_molid 0
    variable next_sel_id 0

    # Selection objects registry: id -> dict
    variable selections
    array set selections {}

    # Atom database: molid -> list of atom dicts
    # Each atom: {index resid chain resname name segname}
    variable atom_db
    array set atom_db {}

    # Per-frame measure results
    # Key: "hbonds" or "contacts"
    # Value: dict of frame -> result, or a single result for all frames
    variable measure_hbonds_result {{} {} {}}
    variable measure_contacts_result {{} {}}

    # Per-frame overrides: frame_idx -> result
    variable measure_hbonds_per_frame
    array set measure_hbonds_per_frame {}
    variable measure_contacts_per_frame
    array set measure_contacts_per_frame {}

    # Current frame being analyzed (set by sel_dispatch frame)
    variable current_analysis_frame 0

    # Track measure call count (for verifying call patterns)
    variable measure_hbonds_call_count 0
    variable measure_contacts_call_count 0

    # Last messagebox captured
    variable last_messagebox {}
}

################################################################################
# Setup / Reset
################################################################################

proc ::MockVMD::reset {} {
    variable molecules
    variable top_molid
    variable next_sel_id
    variable selections
    variable atom_db
    variable measure_hbonds_result
    variable measure_contacts_result
    variable measure_hbonds_per_frame
    variable measure_contacts_per_frame
    variable current_analysis_frame
    variable measure_hbonds_call_count
    variable measure_contacts_call_count
    variable last_messagebox

    array unset molecules
    array set molecules {}
    set top_molid 0
    set next_sel_id 0
    array unset selections
    array set selections {}
    array unset atom_db
    array set atom_db {}
    set measure_hbonds_result {{} {} {}}
    set measure_contacts_result {{} {}}
    array unset measure_hbonds_per_frame
    array set measure_hbonds_per_frame {}
    array unset measure_contacts_per_frame
    array set measure_contacts_per_frame {}
    set current_analysis_frame 0
    set measure_hbonds_call_count 0
    set measure_contacts_call_count 0
    set last_messagebox {}
}

################################################################################
# Molecule & Atom Setup
################################################################################

proc ::MockVMD::add_molecule {molid args} {
    variable molecules

    set opts [dict create \
        numframes 10 \
        frame 0 \
        numatoms 100 \
        name "test_molecule"]
    dict for {k v} $args { dict set opts $k $v }

    set molecules($molid) $opts
}

proc ::MockVMD::add_atoms {molid atoms} {
    # atoms: list of lists, each: {index resid chain resname name segname}
    variable atom_db
    set atom_db($molid) $atoms
}

proc ::MockVMD::set_measure_hbonds {result} {
    variable measure_hbonds_result
    set measure_hbonds_result $result
}

proc ::MockVMD::set_measure_contacts {result} {
    variable measure_contacts_result
    set measure_contacts_result $result
}

proc ::MockVMD::set_measure_hbonds_for_frame {frame result} {
    variable measure_hbonds_per_frame
    set measure_hbonds_per_frame($frame) $result
}

proc ::MockVMD::set_measure_contacts_for_frame {frame result} {
    variable measure_contacts_per_frame
    set measure_contacts_per_frame($frame) $result
}

################################################################################
# Mock: molinfo
################################################################################

proc molinfo {args} {
    if {[lindex $args 0] eq "top"} {
        return $::MockVMD::top_molid
    }

    set molid [lindex $args 0]

    if {[lindex $args 1] eq "get"} {
        set field [lindex $args 2]
        if {[info exists ::MockVMD::molecules($molid)]} {
            set mol $::MockVMD::molecules($molid)
            if {[dict exists $mol $field]} {
                return [dict get $mol $field]
            }
        }
        return 0
    }

    return $::MockVMD::top_molid
}

################################################################################
# Mock: atomselect
################################################################################

proc atomselect {molid seltext args} {
    variable ::MockVMD::next_sel_id
    variable ::MockVMD::selections

    set sel_id "sel${::MockVMD::next_sel_id}"
    incr ::MockVMD::next_sel_id

    # Parse optional args (frame N)
    set frame 0
    for {set i 0} {$i < [llength $args]} {incr i} {
        if {[lindex $args $i] eq "frame"} {
            incr i
            set frame [lindex $args $i]
        }
    }

    # Filter atoms by selection text if atom_db is populated
    set matched_atoms [::MockVMD::filter_atoms $molid $seltext]
    set num_atoms [llength $matched_atoms]

    # If no atom_db, use default count
    if {![info exists ::MockVMD::atom_db($molid)] || [llength $::MockVMD::atom_db($molid)] == 0} {
        set num_atoms 50
    }

    set ::MockVMD::selections($sel_id) [dict create \
        text $seltext \
        molid $molid \
        frame $frame \
        num_atoms $num_atoms \
        matched_atoms $matched_atoms]

    # Create the selection command (object-like proc)
    proc ::$sel_id {subcmd args} "
        return \[::MockVMD::sel_dispatch $sel_id \$subcmd {*}\$args\]
    "

    return $sel_id
}

proc ::MockVMD::filter_atoms {molid seltext} {
    # Simple selection text matching against atom database
    # Supports: "protein", "chain X", "resname X Y Z", "name X Y Z",
    # and compound selections with "and" / parentheses
    variable atom_db

    if {![info exists atom_db($molid)] || [llength $atom_db($molid)] == 0} {
        return {}
    }

    set all_atoms $atom_db($molid)

    # Trivial "all" or "protein" matches everything in our test data
    set stripped [string trim $seltext]
    if {$stripped eq "all" || $stripped eq "protein"} {
        return $all_atoms
    }

    # Handle compound "and" selections by splitting and intersecting
    # First, strip outer parentheses
    set text [string trim $stripped "()"]

    # Split on " and " (handling parenthesized sub-expressions)
    set clauses [split_and_clauses $stripped]

    if {[llength $clauses] > 1} {
        # Intersect results of each clause
        set result $all_atoms
        foreach clause $clauses {
            set clause_result [filter_atoms_simple $molid $clause $all_atoms]
            set result [intersect_atoms $result $clause_result]
        }
        return $result
    }

    return [filter_atoms_simple $molid $stripped $all_atoms]
}

proc ::MockVMD::split_and_clauses {text} {
    # Split "(...) and (...)" into list of clauses
    # Simple approach: split on " and " at top level
    set result {}
    set depth 0
    set current ""

    foreach word [split $text " "] {
        # Track parenthesis depth
        set opens [regsub -all {[^(]} $word "" _tmp; string length $word; expr {[string length $word] - [string length [string map {( ""} $word]]}]
        set closes [expr {[string length $word] - [string length [string map {) ""} $word]]}]
        set depth [expr {$depth + $opens - $closes}]

        if {$word eq "and" && $depth == 0 && $current ne ""} {
            lappend result [string trim $current]
            set current ""
        } else {
            append current " $word"
        }
    }
    if {[string trim $current] ne ""} {
        lappend result [string trim $current]
    }
    return $result
}

proc ::MockVMD::intersect_atoms {list1 list2} {
    # Intersect two atom lists by index
    set idx_set [dict create]
    foreach atom $list2 {
        dict set idx_set [lindex $atom 0] 1
    }
    set result {}
    foreach atom $list1 {
        if {[dict exists $idx_set [lindex $atom 0]]} {
            lappend result $atom
        }
    }
    return $result
}

proc ::MockVMD::filter_atoms_simple {molid text all_atoms} {
    # Filter atoms by a single simple clause
    set text [string trim $text "() "]

    # "protein" or "all"
    if {$text eq "all" || $text eq "protein"} {
        return $all_atoms
    }

    # "chain X"
    if {[regexp {^chain\s+(\S+)$} $text -> chain_val]} {
        set result {}
        foreach atom $all_atoms {
            if {[lindex $atom 2] eq $chain_val} {
                lappend result $atom
            }
        }
        return $result
    }

    # "resname X Y Z ..."
    if {[regexp {^resname\s+(.+)$} $text -> resnames_str]} {
        set allowed [split [string trim $resnames_str]]
        set result {}
        foreach atom $all_atoms {
            if {[lsearch -exact $allowed [lindex $atom 3]] >= 0} {
                lappend result $atom
            }
        }
        return $result
    }

    # "name X Y Z ..."
    if {[regexp {^name\s+(.+)$} $text -> names_str]} {
        set allowed [split [string trim $names_str]]
        set result {}
        foreach atom $all_atoms {
            if {[lsearch -exact $allowed [lindex $atom 4]] >= 0} {
                lappend result $atom
            }
        }
        return $result
    }

    # "backbone" / "sidechain" / "noh" — return all (simplification for tests)
    if {$text eq "backbone" || $text eq "sidechain" || $text eq "noh"} {
        return $all_atoms
    }

    # Compound with resname and name: "(resname X Y) and (name A B)"
    # Already handled by split_and_clauses + intersection

    # Default: return all atoms (permissive for tests)
    return $all_atoms
}

proc ::MockVMD::sel_dispatch {sel_id subcmd args} {
    variable selections
    variable current_analysis_frame

    if {![info exists selections($sel_id)]} {
        error "Selection $sel_id does not exist"
    }

    switch $subcmd {
        "num" {
            return [dict get $selections($sel_id) num_atoms]
        }
        "delete" {
            catch {rename ::$sel_id ""}
            unset selections($sel_id)
            return
        }
        "text" {
            return [dict get $selections($sel_id) text]
        }
        "frame" {
            if {[llength $args] > 0} {
                set frame_val [lindex $args 0]
                dict set selections($sel_id) frame $frame_val
                set current_analysis_frame $frame_val
                return
            }
            return [dict get $selections($sel_id) frame]
        }
        "update" {
            return
        }
        "get" {
            set fields [lindex $args 0]
            set matched [dict get $selections($sel_id) matched_atoms]
            if {[llength $matched] == 0} {
                return {}
            }
            # Return atom data matching the requested field layout
            # Our atoms are stored as {index resid chain resname name segname}
            # Common requests: {index resid chain resname name segname}, {resid chain resname}
            set field_indices [list]
            foreach f $fields {
                switch $f {
                    "index"   { lappend field_indices 0 }
                    "resid"   { lappend field_indices 1 }
                    "chain"   { lappend field_indices 2 }
                    "resname" { lappend field_indices 3 }
                    "name"    { lappend field_indices 4 }
                    "segname" { lappend field_indices 5 }
                    default   { lappend field_indices -1 }
                }
            }
            set result {}
            foreach atom $matched {
                set row {}
                foreach fi $field_indices {
                    if {$fi >= 0 && $fi < [llength $atom]} {
                        lappend row [lindex $atom $fi]
                    } else {
                        lappend row ""
                    }
                }
                lappend result $row
            }
            return $result
        }
        default {
            return ""
        }
    }
}

################################################################################
# Mock: measure
################################################################################

proc measure {subcmd args} {
    switch $subcmd {
        "hbonds" {
            incr ::MockVMD::measure_hbonds_call_count
            set frame $::MockVMD::current_analysis_frame
            if {[info exists ::MockVMD::measure_hbonds_per_frame($frame)]} {
                set raw $::MockVMD::measure_hbonds_per_frame($frame)
            } else {
                set raw $::MockVMD::measure_hbonds_result
            }
            # Filter hbond results: donors must be in sel1, acceptors in sel2
            # Args: cutoff angle sel1 ?sel2?
            return [::MockVMD::filter_hbonds_result $raw $args]
        }
        "contacts" {
            incr ::MockVMD::measure_contacts_call_count
            set frame $::MockVMD::current_analysis_frame
            if {[info exists ::MockVMD::measure_contacts_per_frame($frame)]} {
                set raw $::MockVMD::measure_contacts_per_frame($frame)
            } else {
                set raw $::MockVMD::measure_contacts_result
            }
            # Filter contact results: idx1 must be in sel1, idx2 in sel2
            # Args: cutoff sel1 sel2
            return [::MockVMD::filter_contacts_result $raw $args]
        }
        default {
            error "Mock measure: unknown subcommand '$subcmd'"
        }
    }
}

proc ::MockVMD::get_selection_indices {sel_id} {
    # Get the set of atom indices matched by a selection
    variable selections
    if {![info exists selections($sel_id)]} {
        return {}
    }
    set matched [dict get $selections($sel_id) matched_atoms]
    set indices {}
    foreach atom $matched {
        lappend indices [lindex $atom 0]
    }
    return $indices
}

proc ::MockVMD::filter_hbonds_result {raw args_list} {
    # Args for measure hbonds: cutoff angle sel1 ?sel2?
    if {[llength $args_list] < 3} {
        return $raw
    }
    set sel1 [lindex $args_list 2]
    set sel2 $sel1
    if {[llength $args_list] >= 4} {
        set sel2 [lindex $args_list 3]
    }

    set idx1_set [get_selection_indices $sel1]
    set idx2_set [get_selection_indices $sel2]
    if {[llength $idx1_set] == 0 && [llength $idx2_set] == 0} {
        return $raw
    }

    lassign $raw donors acceptors hydrogens

    set new_donors {}
    set new_acceptors {}
    set new_hydrogens {}

    for {set i 0} {$i < [llength $donors]} {incr i} {
        set d [lindex $donors $i]
        set a [lindex $acceptors $i]
        # Donor should be in sel1 or sel2 (both directions checked)
        set d_in_1 [expr {[lsearch -exact $idx1_set $d] >= 0}]
        set d_in_2 [expr {[lsearch -exact $idx2_set $d] >= 0}]
        set a_in_1 [expr {[lsearch -exact $idx1_set $a] >= 0}]
        set a_in_2 [expr {[lsearch -exact $idx2_set $a] >= 0}]

        if {($d_in_1 && $a_in_2) || ($d_in_2 && $a_in_1) || ($d_in_1 && $a_in_1)} {
            lappend new_donors $d
            lappend new_acceptors $a
            if {[llength $hydrogens] > $i} {
                lappend new_hydrogens [lindex $hydrogens $i]
            }
        }
    }

    return [list $new_donors $new_acceptors $new_hydrogens]
}

proc ::MockVMD::filter_contacts_result {raw args_list} {
    # Args for measure contacts: cutoff sel1 sel2
    if {[llength $args_list] < 3} {
        return $raw
    }
    set sel1 [lindex $args_list 1]
    set sel2 [lindex $args_list 2]

    set idx1_set [get_selection_indices $sel1]
    set idx2_set [get_selection_indices $sel2]
    if {[llength $idx1_set] == 0 && [llength $idx2_set] == 0} {
        return $raw
    }

    lassign $raw indices1 indices2

    set new_idx1 {}
    set new_idx2 {}

    for {set i 0} {$i < [llength $indices1]} {incr i} {
        set a [lindex $indices1 $i]
        set b [lindex $indices2 $i]
        # Check both orderings (a in sel1 & b in sel2, or a in sel2 & b in sel1)
        set a_in_1 [expr {[lsearch -exact $idx1_set $a] >= 0}]
        set b_in_2 [expr {[lsearch -exact $idx2_set $b] >= 0}]
        set a_in_2 [expr {[lsearch -exact $idx2_set $a] >= 0}]
        set b_in_1 [expr {[lsearch -exact $idx1_set $b] >= 0}]

        if {($a_in_1 && $b_in_2) || ($a_in_2 && $b_in_1)} {
            lappend new_idx1 $a
            lappend new_idx2 $b
        }
    }

    return [list $new_idx1 $new_idx2]
}

################################################################################
# Mock: tk_messageBox
################################################################################

proc tk_messageBox {args} {
    set ::MockVMD::last_messagebox $args
    return "ok"
}

################################################################################
# Convenience: Build a small test protein
################################################################################

proc ::MockVMD::build_test_protein {molid} {
    # Creates a small protein-like atom database for molid
    # 6 residues across 2 chains with typical atom names
    # Chain A: SER10 (polar), ASP15 (acidic), ALA20 (hydrophobic)
    # Chain B: LYS25 (basic), GLU30 (acidic), VAL35 (hydrophobic)

    set atoms {}
    # index resid chain resname name segname

    # SER10 chain A
    lappend atoms {0  10 A SER N    P1}
    lappend atoms {1  10 A SER CA   P1}
    lappend atoms {2  10 A SER CB   P1}
    lappend atoms {3  10 A SER OG   P1}
    lappend atoms {4  10 A SER C    P1}
    lappend atoms {5  10 A SER O    P1}

    # ASP15 chain A (acidic - salt bridge capable)
    lappend atoms {6  15 A ASP N    P1}
    lappend atoms {7  15 A ASP CA   P1}
    lappend atoms {8  15 A ASP CB   P1}
    lappend atoms {9  15 A ASP OD1  P1}
    lappend atoms {10 15 A ASP OD2  P1}
    lappend atoms {11 15 A ASP C    P1}
    lappend atoms {12 15 A ASP O    P1}

    # ALA20 chain A (hydrophobic)
    lappend atoms {13 20 A ALA N    P1}
    lappend atoms {14 20 A ALA CA   P1}
    lappend atoms {15 20 A ALA CB   P1}
    lappend atoms {16 20 A ALA C    P1}
    lappend atoms {17 20 A ALA O    P1}

    # LYS25 chain B (basic - salt bridge capable)
    lappend atoms {18 25 B LYS N    P2}
    lappend atoms {19 25 B LYS CA   P2}
    lappend atoms {20 25 B LYS CB   P2}
    lappend atoms {21 25 B LYS CG   P2}
    lappend atoms {22 25 B LYS CD   P2}
    lappend atoms {23 25 B LYS CE   P2}
    lappend atoms {24 25 B LYS NZ   P2}
    lappend atoms {25 25 B LYS C    P2}
    lappend atoms {26 25 B LYS O    P2}

    # GLU30 chain B (acidic)
    lappend atoms {27 30 B GLU N    P2}
    lappend atoms {28 30 B GLU CA   P2}
    lappend atoms {29 30 B GLU CB   P2}
    lappend atoms {30 30 B GLU CG   P2}
    lappend atoms {31 30 B GLU OE1  P2}
    lappend atoms {32 30 B GLU OE2  P2}
    lappend atoms {33 30 B GLU C    P2}
    lappend atoms {34 30 B GLU O    P2}

    # VAL35 chain B (hydrophobic)
    lappend atoms {35 35 B VAL N    P2}
    lappend atoms {36 35 B VAL CA   P2}
    lappend atoms {37 35 B VAL CB   P2}
    lappend atoms {38 35 B VAL CG1  P2}
    lappend atoms {39 35 B VAL CG2  P2}
    lappend atoms {40 35 B VAL C    P2}
    lappend atoms {41 35 B VAL O    P2}

    add_atoms $molid $atoms
    add_molecule $molid numframes 10 frame 0 numatoms [llength $atoms]
}

################################################################################
# Initialize default molecule
################################################################################

::MockVMD::add_molecule 0 numframes 10 frame 0 numatoms 100
