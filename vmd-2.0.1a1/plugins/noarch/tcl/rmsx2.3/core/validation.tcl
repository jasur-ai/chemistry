################################################################################
# Selection Validation Module - Validates atom selections for fitting
################################################################################
# This module provides validation for atom selections when fitting structures
# to a reference molecule. It checks for atom count mismatches and provides
# user-friendly suggestions for resolving issues.
################################################################################

namespace eval ::RMSDTK::Validation {

    # Validate that selections match between mobile and reference molecules
    # Returns: dict with {valid, mobile_atoms, ref_atoms, message, suggestions}
    proc validate_selection_match {mobile_molid ref_molid selString {ref_frame 0}} {
        set result [dict create valid 1 mobile_atoms 0 ref_atoms 0 message "" suggestions {}]

        # If reference is "self" or same molecule, no cross-molecule validation needed
        if {$ref_molid eq "self" || $mobile_molid == $ref_molid} {
            # Just validate that selection has atoms on the mobile molecule
            if {[catch {atomselect $mobile_molid $selString} sel]} {
                dict set result valid 0
                dict set result message "Invalid selection syntax: $selString"
                return $result
            }

            set natoms [$sel num]
            $sel delete

            if {$natoms == 0} {
                dict set result valid 0
                dict set result message "Selection '$selString' matches 0 atoms"
                dict set result suggestions [list "Check that your selection syntax is correct" \
                    "Verify the molecule contains the atoms you're selecting"]
            } else {
                dict set result mobile_atoms $natoms
                dict set result ref_atoms $natoms
            }
            return $result
        }

        # Cross-molecule validation
        # Create selections on both molecules
        if {[catch {atomselect $mobile_molid $selString} mobile_sel]} {
            dict set result valid 0
            dict set result message "Invalid selection on molecule $mobile_molid: $mobile_sel"
            return $result
        }

        if {[catch {atomselect $ref_molid $selString frame $ref_frame} ref_sel]} {
            $mobile_sel delete
            dict set result valid 0
            dict set result message "Invalid selection on reference molecule $ref_molid: $ref_sel"
            return $result
        }

        set mobile_atoms [$mobile_sel num]
        set ref_atoms [$ref_sel num]

        dict set result mobile_atoms $mobile_atoms
        dict set result ref_atoms $ref_atoms

        # Check for zero atoms
        if {$mobile_atoms == 0} {
            dict set result valid 0
            dict set result message "Selection matches 0 atoms on molecule $mobile_molid"
            dict set result suggestions [list "Check that your selection syntax is correct" \
                "Verify the molecule contains the atoms you're selecting"]
            $mobile_sel delete
            $ref_sel delete
            return $result
        }

        if {$ref_atoms == 0} {
            dict set result valid 0
            dict set result message "Selection matches 0 atoms on reference molecule $ref_molid"
            dict set result suggestions [list "Check that your selection syntax is correct" \
                "Verify the reference molecule contains the atoms you're selecting"]
            $mobile_sel delete
            $ref_sel delete
            return $result
        }

        # Check for atom count mismatch
        if {$mobile_atoms != $ref_atoms} {
            dict set result valid 0

            # Analyze the mismatch to provide helpful suggestions
            set suggestions [analyze_mismatch $mobile_molid $ref_molid $selString $mobile_sel $ref_sel]

            dict set result message "Atom count mismatch: molecule $mobile_molid has $mobile_atoms atoms, reference molecule $ref_molid has $ref_atoms atoms"
            dict set result suggestions $suggestions
        }

        $mobile_sel delete
        $ref_sel delete

        return $result
    }

    # Analyze the mismatch and provide suggestions
    proc analyze_mismatch {mobile_molid ref_molid selString mobile_sel ref_sel} {
        set suggestions {}

        # Get residue counts
        set mobile_residues [llength [lsort -unique [$mobile_sel get residue]]]
        set ref_residues [llength [lsort -unique [$ref_sel get residue]]]

        # Check if residue counts match (suggests sidechain differences)
        if {$mobile_residues == $ref_residues} {
            lappend suggestions "The residue counts match ($mobile_residues residues) but atom counts differ."
            lappend suggestions "This often indicates mutations or different protonation states."
            lappend suggestions "Try using 'Backbone' modifier to select only backbone atoms (N, CA, C, O)."
            lappend suggestions "Or use 'Trace (CA)' modifier to select only alpha carbons."
        } else {
            lappend suggestions "The residue counts differ: mobile has $mobile_residues, reference has $ref_residues residues."
            lappend suggestions "This may indicate insertions, deletions, or different chain compositions."
        }

        # Test backbone selection
        set backbone_match [test_alternative_selection $mobile_molid $ref_molid "($selString) and backbone"]
        if {[dict get $backbone_match valid]} {
            set bb_atoms [dict get $backbone_match mobile_atoms]
            lappend suggestions "Backbone selection would match: $bb_atoms atoms on both molecules."
        }

        # Test CA-only selection
        set ca_match [test_alternative_selection $mobile_molid $ref_molid "($selString) and name CA"]
        if {[dict get $ca_match valid]} {
            set ca_atoms [dict get $ca_match mobile_atoms]
            lappend suggestions "Alpha-carbon (CA) selection would match: $ca_atoms atoms on both molecules."
        }

        # Test without hydrogens
        set noh_match [test_alternative_selection $mobile_molid $ref_molid "($selString) and noh"]
        if {[dict get $noh_match valid]} {
            set noh_atoms [dict get $noh_match mobile_atoms]
            lappend suggestions "Selection without hydrogens would match: $noh_atoms atoms on both molecules."
        }

        return $suggestions
    }

    # Test if an alternative selection would work
    proc test_alternative_selection {mobile_molid ref_molid selString} {
        set result [dict create valid 0 mobile_atoms 0 ref_atoms 0]

        if {[catch {atomselect $mobile_molid $selString} mobile_sel]} {
            return $result
        }
        if {[catch {atomselect $ref_molid $selString} ref_sel]} {
            $mobile_sel delete
            return $result
        }

        set mobile_atoms [$mobile_sel num]
        set ref_atoms [$ref_sel num]

        $mobile_sel delete
        $ref_sel delete

        dict set result mobile_atoms $mobile_atoms
        dict set result ref_atoms $ref_atoms

        if {$mobile_atoms > 0 && $mobile_atoms == $ref_atoms} {
            dict set result valid 1
        }

        return $result
    }

    # Show validation error dialog with suggestions
    # Returns: "retry" if user wants to modify selection, "cancel" to abort, "ignore" to proceed anyway
    proc show_mismatch_dialog {validation_result mobile_molid ref_molid selString} {
        set w [::RMSDTK::GUI::get_window]

        set mobile_atoms [dict get $validation_result mobile_atoms]
        set ref_atoms [dict get $validation_result ref_atoms]
        set message [dict get $validation_result message]
        set suggestions [dict get $validation_result suggestions]

        # Get molecule names for clearer message
        set mobile_name [molinfo $mobile_molid get name]
        set ref_name [molinfo $ref_molid get name]

        # Build the message
        set detail_msg "RMSD/RMSF fitting requires the same number of atoms in both structures.\n\n"
        append detail_msg "Current selection: $selString\n\n"
        append detail_msg "Mobile molecule ($mobile_molid): $mobile_name\n"
        append detail_msg "  Atoms selected: $mobile_atoms\n\n"
        append detail_msg "Reference molecule ($ref_molid): $ref_name\n"
        append detail_msg "  Atoms selected: $ref_atoms\n\n"
        append detail_msg "Difference: [expr {abs($mobile_atoms - $ref_atoms)}] atoms\n\n"

        if {[llength $suggestions] > 0} {
            append detail_msg "Suggestions:\n"
            foreach sugg $suggestions {
                append detail_msg "  - $sugg\n"
            }
        }

        # Create custom dialog
        set dialog_result [create_validation_dialog $w "Selection Mismatch" $detail_msg]

        return $dialog_result
    }

    # Create a custom dialog with options
    proc create_validation_dialog {parent title message} {
        set dlg .rmsx_validation_dialog
        catch {destroy $dlg}

        toplevel $dlg
        wm title $dlg $title
        wm transient $dlg $parent
        wm resizable $dlg 0 0

        # Position near parent
        set x [expr {[winfo rootx $parent] + 50}]
        set y [expr {[winfo rooty $parent] + 50}]
        wm geometry $dlg +$x+$y

        # Icon and message
        frame $dlg.top -padx 10 -pady 10
        pack $dlg.top -fill both -expand 1

        label $dlg.top.icon -text "\u26A0" -font {Helvetica 32} -fg "#e65100"
        pack $dlg.top.icon -side left -padx {0 15}

        # Scrollable text for message
        frame $dlg.top.msg_frame
        pack $dlg.top.msg_frame -side left -fill both -expand 1

        text $dlg.top.msg_frame.text -wrap word -width 60 -height 18 -relief flat \
            -font {Helvetica 11} -bg [$dlg cget -bg] -cursor arrow
        $dlg.top.msg_frame.text insert 1.0 $message
        $dlg.top.msg_frame.text configure -state disabled
        pack $dlg.top.msg_frame.text -fill both -expand 1

        # Buttons
        frame $dlg.buttons -padx 10 -pady 10
        pack $dlg.buttons -fill x

        set result ""

        button $dlg.buttons.backbone -text "Use Backbone" -width 14 \
            -command [list set ::RMSDTK::Validation::dialog_result "backbone"]
        button $dlg.buttons.ca -text "Use CA Only" -width 14 \
            -command [list set ::RMSDTK::Validation::dialog_result "ca"]
        button $dlg.buttons.cancel -text "Cancel" -width 10 \
            -command [list set ::RMSDTK::Validation::dialog_result "cancel"]

        pack $dlg.buttons.cancel -side right -padx 5
        pack $dlg.buttons.ca -side right -padx 5
        pack $dlg.buttons.backbone -side right -padx 5

        # Make dialog modal
        grab set $dlg

        # Wait for user response
        variable dialog_result ""
        vwait ::RMSDTK::Validation::dialog_result

        set response $::RMSDTK::Validation::dialog_result

        catch {destroy $dlg}

        return $response
    }

    # Validate before running analysis - main entry point
    # Returns: 1 if OK to proceed, 0 if should abort
    proc validate_before_analysis {} {
        # Get current configuration
        set refMolecule [::RMSDTK::Config::get referenceMolecule]
        set selString [::RMSDTK::Config::get activeSelection]
        set refFrame [::RMSDTK::Input::get_actual_ref_frame]
        if {$refFrame < 0} { set refFrame 0 }

        # If reference is "self", no cross-molecule validation needed
        if {$refMolecule eq "self"} {
            return 1
        }

        # Get selected molecules
        set selected_mols [::RMSDTK::MoleculeTable::get_selected_molecules]
        if {[llength $selected_mols] == 0} {
            return 1  ;# Let the normal "no selection" error handle this
        }

        # Check if reference molecule is valid
        if {![string is integer $refMolecule] || $refMolecule ni [molinfo list]} {
            tk_messageBox -icon error -title "Invalid Reference" \
                -message "The selected reference molecule is no longer available."
            return 0
        }

        # Validate each selected molecule against the reference
        foreach molid $selected_mols {
            # Skip if validating against itself
            if {$molid == $refMolecule} continue

            set validation [validate_selection_match $molid $refMolecule $selString $refFrame]

            if {![dict get $validation valid]} {
                # Show dialog and get user response
                set response [show_mismatch_dialog $validation $molid $refMolecule $selString]

                switch $response {
                    "backbone" {
                        # Enable backbone modifier and retry validation
                        ::RMSDTK::Config::setval backboneModifier 1
                        ::RMSDTK::Config::setval traceModifier 0
                        ::RMSDTK::Input::update_active_selection

                        # Revalidate with new selection
                        set new_selString [::RMSDTK::Config::get activeSelection]
                        set revalidation [validate_selection_match $molid $refMolecule $new_selString $refFrame]

                        if {![dict get $revalidation valid]} {
                            tk_messageBox -icon error -title "Still Mismatched" \
                                -message "Backbone selection still doesn't match:\nMobile: [dict get $revalidation mobile_atoms] atoms\nReference: [dict get $revalidation ref_atoms] atoms\n\nPlease adjust your selection manually."
                            return 0
                        }
                        # Continue with backbone selection
                        puts "Using backbone selection: $new_selString"
                    }
                    "ca" {
                        # Enable CA trace modifier and retry validation
                        ::RMSDTK::Config::setval traceModifier 1
                        ::RMSDTK::Config::setval backboneModifier 0
                        ::RMSDTK::Input::update_active_selection

                        # Revalidate with new selection
                        set new_selString [::RMSDTK::Config::get activeSelection]
                        set revalidation [validate_selection_match $molid $refMolecule $new_selString $refFrame]

                        if {![dict get $revalidation valid]} {
                            tk_messageBox -icon error -title "Still Mismatched" \
                                -message "CA selection still doesn't match:\nMobile: [dict get $revalidation mobile_atoms] atoms\nReference: [dict get $revalidation ref_atoms] atoms\n\nPlease adjust your selection manually."
                            return 0
                        }
                        # Continue with CA selection
                        puts "Using CA-only selection: $new_selString"
                    }
                    "cancel" -
                    default {
                        return 0
                    }
                }
            }
        }

        return 1
    }
}
