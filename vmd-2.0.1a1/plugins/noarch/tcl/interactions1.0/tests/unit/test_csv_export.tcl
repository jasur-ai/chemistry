################################################################################
# Unit Tests: CSV Export Module
# Tests CSV escaping and export functions
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== CSV Export Module Tests ===\n"

# ---- CSV Escaping ----

test csv_escape_plain {Plain value passes through unchanged} -body {
    ::Interactions::Export::csv_escape "hello"
} -result "hello"

test csv_escape_number {Number passes through unchanged} -body {
    ::Interactions::Export::csv_escape "42.5"
} -result "42.5"

test csv_escape_comma {Value with comma gets quoted} -body {
    ::Interactions::Export::csv_escape "hello,world"
} -result {"hello,world"}

test csv_escape_quote {Value with quotes gets escaped and quoted} -body {
    ::Interactions::Export::csv_escape {he said "hi"}
} -result {"he said ""hi"""}

test csv_escape_empty {Empty string passes through} -body {
    ::Interactions::Export::csv_escape ""
} -result ""

test csv_escape_word_with_n {Words containing n are NOT quoted} -body {
    # Regression: old glob pattern matched literal 'n' instead of newline
    list [::Interactions::Export::csv_escape "contact"] \
         [::Interactions::Export::csv_escape "hbond"] \
         [::Interactions::Export::csv_escape "unknown"]
} -result {contact hbond unknown}

test csv_escape_newline {Value with actual newline gets quoted} -body {
    ::Interactions::Export::csv_escape "line1\nline2"
} -result {"line1
line2"}

# ---- Table Export ----

test csv_export_table_creates_file {export_table creates CSV file} -setup {
    reset_all
    ::Interactions::Data::store interactions [make_sample_interactions]
    set tmpfile [file join [file dirname [info script]] _test_table.csv]
} -body {
    ::Interactions::Export::CSV::export_table $tmpfile
    file exists $tmpfile
} -cleanup {
    catch {file delete $tmpfile}
} -result 1

test csv_export_table_header {export_table has correct header} -setup {
    reset_all
    ::Interactions::Data::store interactions [make_sample_interactions]
    set tmpfile [file join [file dirname [info script]] _test_table2.csv]
} -body {
    ::Interactions::Export::CSV::export_table $tmpfile
    set fp [open $tmpfile r]
    set header [gets $fp]
    close $fp
    set header
} -cleanup {
    catch {file delete $tmpfile}
} -result "Type,ResidA,ChainA,ResnameA,ResidB,ChainB,ResnameB,Persistence,ContactType"

test csv_export_table_row_count {export_table has correct number of data rows} -setup {
    reset_all
    ::Interactions::Data::store interactions [make_sample_interactions]
    set tmpfile [file join [file dirname [info script]] _test_table3.csv]
} -body {
    ::Interactions::Export::CSV::export_table $tmpfile
    set fp [open $tmpfile r]
    set lines 0
    while {[gets $fp line] >= 0} { incr lines }
    close $fp
    # 1 header + 6 data rows
    set lines
} -cleanup {
    catch {file delete $tmpfile}
} -result 7

test csv_export_table_empty_errors {export_table errors on empty data} -setup {
    reset_all
} -body {
    set tmpfile [file join [file dirname [info script]] _test_empty.csv]
    catch {::Interactions::Export::CSV::export_table $tmpfile} err
    string match "*No interaction data*" $err
} -cleanup {
    catch {file delete $tmpfile}
} -result 1

# ---- Timeline Export ----

test csv_export_timeline_creates_file {export_timeline creates CSV file} -setup {
    reset_all
    ::Interactions::Data::store timeline_hbonds {3 4 5 3 4}
    ::Interactions::Data::store timeline_salt {1 1 2 1 1}
    ::Interactions::Data::store timeline_contacts {2 3 2 4 3}
    set tmpfile [file join [file dirname [info script]] _test_timeline.csv]
} -body {
    ::Interactions::Export::CSV::export_timeline $tmpfile
    file exists $tmpfile
} -cleanup {
    catch {file delete $tmpfile}
} -result 1

test csv_export_timeline_header {export_timeline has correct header} -setup {
    reset_all
    ::Interactions::Data::store timeline_hbonds {3 4 5}
    ::Interactions::Data::store timeline_salt {1 1 2}
    ::Interactions::Data::store timeline_contacts {2 3 2}
    set tmpfile [file join [file dirname [info script]] _test_timeline2.csv]
} -body {
    ::Interactions::Export::CSV::export_timeline $tmpfile
    set fp [open $tmpfile r]
    set header [gets $fp]
    close $fp
    set header
} -cleanup {
    catch {file delete $tmpfile}
} -result "Frame,H-bonds,Salt_bridges,Contacts,Total"

test csv_export_timeline_row_count {export_timeline has one row per frame} -setup {
    reset_all
    ::Interactions::Data::store timeline_hbonds {3 4 5 3 4}
    ::Interactions::Data::store timeline_salt {1 1 2 1 1}
    ::Interactions::Data::store timeline_contacts {2 3 2 4 3}
    set tmpfile [file join [file dirname [info script]] _test_timeline3.csv]
} -body {
    ::Interactions::Export::CSV::export_timeline $tmpfile
    set fp [open $tmpfile r]
    set lines 0
    while {[gets $fp line] >= 0} { incr lines }
    close $fp
    # 1 header + 5 data rows
    set lines
} -cleanup {
    catch {file delete $tmpfile}
} -result 6

test csv_export_timeline_total_column {Timeline total column sums correctly} -setup {
    reset_all
    ::Interactions::Data::store timeline_hbonds {3}
    ::Interactions::Data::store timeline_salt {2}
    ::Interactions::Data::store timeline_contacts {5}
    set tmpfile [file join [file dirname [info script]] _test_timeline4.csv]
} -body {
    ::Interactions::Export::CSV::export_timeline $tmpfile
    set fp [open $tmpfile r]
    gets $fp  ;# skip header
    set row [gets $fp]
    close $fp
    # Row should be: 0,3,2,5,10
    set row
} -cleanup {
    catch {file delete $tmpfile}
} -result "0,3,2,5,10"

test csv_export_timeline_empty_errors {export_timeline errors on empty data} -setup {
    reset_all
} -body {
    set tmpfile [file join [file dirname [info script]] _test_empty_tl.csv]
    catch {::Interactions::Export::CSV::export_timeline $tmpfile} err
    string match "*No timeline data*" $err
} -cleanup {
    catch {file delete $tmpfile}
} -result 1

# ---- Heatmap Export ----

test csv_export_heatmap_creates_file {export_heatmap creates CSV file} -setup {
    reset_all
    ::Interactions::Data::store heatmap_data {{1.0 2.0} {3.0 4.0}}
    ::Interactions::Data::store resinfo_a {SER10:A ASP15:A}
    ::Interactions::Data::store resinfo_b {GLU25:A LYS40:A}
    set tmpfile [file join [file dirname [info script]] _test_heatmap.csv]
} -body {
    ::Interactions::Export::CSV::export_heatmap $tmpfile
    file exists $tmpfile
} -cleanup {
    catch {file delete $tmpfile}
} -result 1

test csv_export_heatmap_header {export_heatmap header contains residue B labels} -setup {
    reset_all
    ::Interactions::Data::store heatmap_data {{1.0 2.0}}
    ::Interactions::Data::store resinfo_a {SER10:A}
    ::Interactions::Data::store resinfo_b {GLU25:A LYS40:A}
    set tmpfile [file join [file dirname [info script]] _test_heatmap2.csv]
} -body {
    ::Interactions::Export::CSV::export_heatmap $tmpfile
    set fp [open $tmpfile r]
    set header [gets $fp]
    close $fp
    set header
} -cleanup {
    catch {file delete $tmpfile}
} -result "Residue,GLU25:A,LYS40:A"

test csv_export_heatmap_data_row {export_heatmap data row has residue A label} -setup {
    reset_all
    ::Interactions::Data::store heatmap_data {{1.0 2.0}}
    ::Interactions::Data::store resinfo_a {SER10:A}
    ::Interactions::Data::store resinfo_b {GLU25:A LYS40:A}
    set tmpfile [file join [file dirname [info script]] _test_heatmap3.csv]
} -body {
    ::Interactions::Export::CSV::export_heatmap $tmpfile
    set fp [open $tmpfile r]
    gets $fp  ;# skip header
    set row [gets $fp]
    close $fp
    set row
} -cleanup {
    catch {file delete $tmpfile}
} -result "SER10:A,1.0,2.0"

test csv_export_heatmap_empty_errors {export_heatmap errors on empty data} -setup {
    reset_all
} -body {
    set tmpfile [file join [file dirname [info script]] _test_empty_hm.csv]
    catch {::Interactions::Export::CSV::export_heatmap $tmpfile} err
    string match "*No heatmap data*" $err
} -cleanup {
    catch {file delete $tmpfile}
} -result 1

# ---- Run all tests ----
cleanupTests
