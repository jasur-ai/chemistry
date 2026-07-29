################################################################################
# P2 Integration Tests: Export Pipeline
# Tests CSV export after full analysis pipeline
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Export Integration Tests (P2) ===\n"

################################################################################
# Helper
################################################################################

proc setup_export_data {} {
    reset_all
    ::MockVMD::build_test_protein 0
    ::MockVMD::add_molecule 0 numframes 4 frame 0 numatoms 42
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierA "none"
    ::Interactions::Config::setval selectionModifierB "none"
    ::Interactions::Config::setval analysisMode "all"
    ::Interactions::Config::setval showHbonds 1
    ::Interactions::Config::setval showSalt 1
    ::Interactions::Config::setval showContacts 1
    ::Interactions::Config::setval hbondDetailedMode 0
    ::Interactions::Config::setval showTiming 0

    # Frame 0-3: H-bond + salt + contact
    for {set f 0} {$f < 4} {incr f} {
        ::MockVMD::set_measure_hbonds_for_frame $f [list {3} {31} {99}]
        ::MockVMD::set_measure_contacts_for_frame $f [list {9 15} {24 37}]
    }

    set results [::Interactions::Analysis::analyze_trajectory 0 ""]
    ::Interactions::Data::store interactions [dict get $results interactions]
    ::Interactions::Data::store hbonds [dict get $results hbonds]
    ::Interactions::Data::store saltbridges [dict get $results saltbridges]
    ::Interactions::Data::store contacts [dict get $results contacts]
    ::Interactions::Data::store timeline_hbonds [dict get $results timeline_hbonds]
    ::Interactions::Data::store timeline_salt [dict get $results timeline_salt]
    ::Interactions::Data::store timeline_contacts [dict get $results timeline_contacts]
    ::Interactions::Data::store heatmap_data [dict get $results heatmap_data]
    ::Interactions::Data::store resinfo_a [dict get $results resinfo_a]
    ::Interactions::Data::store resinfo_b [dict get $results resinfo_b]
}

proc tmpfile {name} {
    return [file join [file dirname [info script]] "_test_${name}"]
}

################################################################################
# CSV Table Export
################################################################################

test export_table_after_analysis {Table export produces valid CSV from pipeline} -setup {
    setup_export_data
    set f [tmpfile "export_table.csv"]
} -body {
    ::Interactions::Export::CSV::export_table $f
    set fp [open $f r]
    set header [gets $fp]
    set rows 0
    while {[gets $fp line] >= 0} { incr rows }
    close $fp
    list [string match "Type,*" $header] $rows
} -cleanup {
    catch {file delete $f}
} -result {1 4}

test export_table_types_present {Exported table has all interaction types} -setup {
    setup_export_data
    set f [tmpfile "export_types.csv"]
} -body {
    ::Interactions::Export::CSV::export_table $f
    set fp [open $f r]
    gets $fp ;# header
    set types {}
    while {[gets $fp line] >= 0} {
        lappend types [lindex [split $line ","] 0]
    }
    close $fp
    lsort $types
} -cleanup {
    catch {file delete $f}
} -result {contact contact hbond salt}

test export_table_persistence_values {Exported persistence values match analysis} -setup {
    setup_export_data
    set f [tmpfile "export_pers.csv"]
} -body {
    ::Interactions::Export::CSV::export_table $f
    set fp [open $f r]
    gets $fp ;# header
    set persistences {}
    while {[gets $fp line] >= 0} {
        lappend persistences [lindex [split $line ","] 7]
    }
    close $fp
    # All interactions present in all 4 frames: 100.0
    set all_100 1
    foreach p $persistences {
        if {$p ne "100.0"} { set all_100 0 }
    }
    set all_100
} -cleanup {
    catch {file delete $f}
} -result 1

test export_table_residue_info {Exported residue info is correct} -setup {
    setup_export_data
    set f [tmpfile "export_resinfo.csv"]
} -body {
    ::Interactions::Export::CSV::export_table $f
    set fp [open $f r]
    gets $fp ;# header
    set line [gets $fp] ;# first data row
    close $fp
    set fields [split $line ","]
    # Type, ResidA, ChainA, ResnameA, ResidB, ChainB, ResnameB, Persistence, ContactType
    # Verify chain fields are single letters
    set chainA [lindex $fields 2]
    set chainB [lindex $fields 5]
    expr {[string length $chainA] == 1 && [string length $chainB] == 1}
} -cleanup {
    catch {file delete $f}
} -result 1

################################################################################
# CSV Timeline Export
################################################################################

test export_timeline_after_analysis {Timeline export from pipeline} -setup {
    setup_export_data
    set f [tmpfile "export_timeline.csv"]
} -body {
    ::Interactions::Export::CSV::export_timeline $f
    set fp [open $f r]
    set header [gets $fp]
    set rows 0
    while {[gets $fp line] >= 0} { incr rows }
    close $fp
    list [string match "Frame,*" $header] $rows
} -cleanup {
    catch {file delete $f}
} -result {1 4}

test export_timeline_total_column {Timeline total = sum of type counts} -setup {
    setup_export_data
    set f [tmpfile "export_tl_total.csv"]
} -body {
    ::Interactions::Export::CSV::export_timeline $f
    set fp [open $f r]
    gets $fp ;# header
    set all_correct 1
    while {[gets $fp line] >= 0} {
        set fields [split $line ","]
        set hb [lindex $fields 1]
        set sb [lindex $fields 2]
        set ct [lindex $fields 3]
        set total [lindex $fields 4]
        if {$total != $hb + $sb + $ct} {
            set all_correct 0
        }
    }
    close $fp
    set all_correct
} -cleanup {
    catch {file delete $f}
} -result 1

test export_timeline_frame_numbering {Timeline frames numbered 0..N-1} -setup {
    setup_export_data
    set f [tmpfile "export_tl_frames.csv"]
} -body {
    ::Interactions::Export::CSV::export_timeline $f
    set fp [open $f r]
    gets $fp ;# header
    set frames {}
    while {[gets $fp line] >= 0} {
        lappend frames [lindex [split $line ","] 0]
    }
    close $fp
    set frames
} -cleanup {
    catch {file delete $f}
} -result {0 1 2 3}

################################################################################
# CSV Heatmap Export
################################################################################

test export_heatmap_after_analysis {Heatmap export from pipeline} -setup {
    setup_export_data
    set f [tmpfile "export_heatmap.csv"]
} -body {
    ::Interactions::Export::CSV::export_heatmap $f
    set fp [open $f r]
    set header [gets $fp]
    set rows 0
    while {[gets $fp line] >= 0} { incr rows }
    close $fp
    # Should have rows = number of residues in selection A
    list [string match "Residue,*" $header] [expr {$rows > 0}]
} -cleanup {
    catch {file delete $f}
} -result {1 1}

test export_heatmap_row_labels {Heatmap rows labeled with residue A info} -setup {
    setup_export_data
    set f [tmpfile "export_hm_labels.csv"]
} -body {
    ::Interactions::Export::CSV::export_heatmap $f
    set fp [open $f r]
    gets $fp ;# header
    set first_row [gets $fp]
    close $fp
    set label [lindex [split $first_row ","] 0]
    # Should be like "SER10:A"
    string match "*:*" $label
} -cleanup {
    catch {file delete $f}
} -result 1

test export_heatmap_has_nonzero {Heatmap has non-zero entries} -setup {
    setup_export_data
    set f [tmpfile "export_hm_data.csv"]
} -body {
    ::Interactions::Export::CSV::export_heatmap $f
    set fp [open $f r]
    gets $fp ;# header
    set has_nonzero 0
    while {[gets $fp line] >= 0} {
        foreach val [lrange [split $line ","] 1 end] {
            if {[string is double $val] && $val > 0} {
                set has_nonzero 1
            }
        }
    }
    close $fp
    set has_nonzero
} -cleanup {
    catch {file delete $f}
} -result 1

################################################################################
# Edge Cases
################################################################################

test export_after_clear_errors {Export errors after clearing data} -setup {
    setup_export_data
    ::Interactions::Data::clear "all"
    set f [tmpfile "export_cleared.csv"]
} -body {
    catch {::Interactions::Export::CSV::export_table $f} err
    string match "*No interaction data*" $err
} -cleanup {
    catch {file delete $f}
} -result 1

# ---- Run all tests ----
cleanupTests
