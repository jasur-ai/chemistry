################################################################################
# Validation Module
# Validates atom selections and analysis parameters
################################################################################

namespace eval ::Interactions::Validation {
    # Residue classifications for interaction detection
    variable charged_positive {ARG LYS HIS}
    variable charged_negative {ASP GLU}
    variable polar_residues {SER THR CYS TYR ASN GLN}
    variable hydrophobic_residues {ALA VAL LEU ILE MET PHE TRP PRO GLY}
    variable aromatic_residues {PHE TYR TRP HIS}
    variable hbond_donors {ARG LYS HIS SER THR TYR ASN GLN TRP}
    variable hbond_acceptors {ASP GLU SER THR TYR ASN GLN}
}

################################################################################
# Selection Validation
################################################################################

proc ::Interactions::Validation::validate_selection {seltext {molid ""}} {
    # Returns dict with: valid (bool), atoms (count), message (string)

    if {$seltext eq ""} {
        return [dict create valid 0 atoms 0 message "Empty selection"]
    }

    # Get molecule ID
    if {$molid eq ""} {
        if {[catch {set molid [molinfo top]}] || $molid < 0} {
            return [dict create valid 0 atoms 0 message "No molecule loaded"]
        }
    }

    # Try to create selection
    if {[catch {set sel [atomselect $molid $seltext]} err]} {
        return [dict create valid 0 atoms 0 message "Invalid selection: $err"]
    }

    set natoms [$sel num]
    $sel delete

    if {$natoms == 0} {
        return [dict create valid 1 atoms 0 message "Selection matches 0 atoms"]
    }

    return [dict create valid 1 atoms $natoms message "$natoms atoms"]
}

proc ::Interactions::Validation::validate_before_analysis {} {
    # Comprehensive validation before running analysis
    # Returns 1 if valid, 0 if not (with user notification)

    set molid [::Interactions::Input::get_selected_molid]
    if {$molid < 0} {
        tk_messageBox -icon error -title "No Molecule" \
            -message "No molecule is selected. Please select a molecule."
        return 0
    }

    # Validate Selection A
    set selA [::Interactions::Config::get_active_selection_a]
    if {$selA eq ""} {
        tk_messageBox -icon error -title "Selection Required" \
            -message "Selection A is required."
        return 0
    }

    set resultA [validate_selection $selA $molid]
    if {![dict get $resultA valid]} {
        tk_messageBox -icon error -title "Invalid Selection A" \
            -message "Selection A is invalid:\n[dict get $resultA message]"
        return 0
    }

    if {[dict get $resultA atoms] == 0} {
        tk_messageBox -icon warning -title "Empty Selection A" \
            -message "Selection A matches no atoms.\nPlease modify the selection."
        return 0
    }

    # Validate Selection B (if not in self mode)
    set selfMode [::Interactions::Config::get selfMode]
    if {!$selfMode} {
        set selB [::Interactions::Config::get_active_selection_b]
        if {$selB ne ""} {
            set resultB [validate_selection $selB $molid]
            if {![dict get $resultB valid]} {
                tk_messageBox -icon error -title "Invalid Selection B" \
                    -message "Selection B is invalid:\n[dict get $resultB message]"
                return 0
            }

            if {[dict get $resultB atoms] == 0} {
                tk_messageBox -icon warning -title "Empty Selection B" \
                    -message "Selection B matches no atoms.\nPlease modify the selection or enable 'Self interactions' mode."
                return 0
            }
        }
    }

    # Validate cutoffs
    set hbondDist [::Interactions::Config::get hbondDist]
    set saltDist [::Interactions::Config::get saltDist]
    set contactDist [::Interactions::Config::get contactDist]

    if {$hbondDist <= 0 || $hbondDist > 10} {
        tk_messageBox -icon error -title "Invalid Cutoff" \
            -message "H-bond distance cutoff must be between 0 and 10 Å."
        return 0
    }

    if {$saltDist <= 0 || $saltDist > 10} {
        tk_messageBox -icon error -title "Invalid Cutoff" \
            -message "Salt bridge distance cutoff must be between 0 and 10 Å."
        return 0
    }

    if {$contactDist <= 0 || $contactDist > 15} {
        tk_messageBox -icon error -title "Invalid Cutoff" \
            -message "Contact distance cutoff must be between 0 and 15 Å."
        return 0
    }

    # Validate frame range
    set numFrames [molinfo $molid get numframes]
    if {$numFrames == 0} {
        tk_messageBox -icon error -title "No Frames" \
            -message "The molecule has no frames loaded."
        return 0
    }

    set mode [::Interactions::Config::get analysisMode]
    if {$mode eq "range"} {
        set frameStart [::Interactions::Config::get frameStart]
        set frameEnd [::Interactions::Config::get frameEnd]

        if {$frameStart < 0 || $frameStart >= $numFrames} {
            tk_messageBox -icon error -title "Invalid Frame Range" \
                -message "Start frame must be between 0 and [expr {$numFrames - 1}]."
            return 0
        }

        if {$frameEnd >= 0 && $frameEnd < $frameStart} {
            tk_messageBox -icon error -title "Invalid Frame Range" \
                -message "End frame must be >= start frame."
            return 0
        }
    }

    return 1
}

################################################################################
# Residue Classification
################################################################################

proc ::Interactions::Validation::is_charged_positive {resname} {
    variable charged_positive
    return [expr {[lsearch -exact $charged_positive $resname] >= 0}]
}

proc ::Interactions::Validation::is_charged_negative {resname} {
    variable charged_negative
    return [expr {[lsearch -exact $charged_negative $resname] >= 0}]
}

proc ::Interactions::Validation::is_charged {resname} {
    return [expr {[is_charged_positive $resname] || [is_charged_negative $resname]}]
}

proc ::Interactions::Validation::is_polar {resname} {
    variable polar_residues
    variable charged_positive
    variable charged_negative

    if {[lsearch -exact $polar_residues $resname] >= 0} {
        return 1
    }
    if {[lsearch -exact $charged_positive $resname] >= 0} {
        return 1
    }
    if {[lsearch -exact $charged_negative $resname] >= 0} {
        return 1
    }
    return 0
}

proc ::Interactions::Validation::is_hydrophobic {resname} {
    variable hydrophobic_residues
    return [expr {[lsearch -exact $hydrophobic_residues $resname] >= 0}]
}

proc ::Interactions::Validation::is_aromatic {resname} {
    variable aromatic_residues
    return [expr {[lsearch -exact $aromatic_residues $resname] >= 0}]
}

proc ::Interactions::Validation::can_donate_hbond {resname} {
    variable hbond_donors
    return [expr {[lsearch -exact $hbond_donors $resname] >= 0}]
}

proc ::Interactions::Validation::can_accept_hbond {resname} {
    variable hbond_acceptors
    return [expr {[lsearch -exact $hbond_acceptors $resname] >= 0}]
}

proc ::Interactions::Validation::classify_contact {resnameA resnameB} {
    # Returns the type of contact based on residue properties

    set polarA [is_polar $resnameA]
    set polarB [is_polar $resnameB]

    if {$polarA && $polarB} {
        return "polar"
    } elseif {!$polarA && !$polarB} {
        return "apolar"
    } else {
        return "mixed"
    }
}

################################################################################
# Salt Bridge Detection Helper
################################################################################

proc ::Interactions::Validation::can_form_salt_bridge {resnameA resnameB} {
    # Returns 1 if the two residues can form a salt bridge
    set posA [is_charged_positive $resnameA]
    set negA [is_charged_negative $resnameA]
    set posB [is_charged_positive $resnameB]
    set negB [is_charged_negative $resnameB]

    # Need one positive and one negative
    return [expr {($posA && $negB) || ($negA && $posB)}]
}

puts "Interactions::Validation module loaded"
