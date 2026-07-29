################################################################################
# P3 Integration Tests: Export Manager
# Tests export dispatcher error handling and flow
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

# Load export manager module
source [file join $_plugin_dir export export_manager.tcl]

puts "\n=== Export Manager Integration Tests (P3) ===\n"

# Mock tk_getSaveFile to simulate user cancel and file selection
proc tk_getSaveFile {args} {
    variable _mock_save_file_result
    if {[info exists _mock_save_file_result]} {
        return $_mock_save_file_result
    }
    return ""
}

# Mock StatusBar
namespace eval ::Interactions::StatusBar {
    variable last_status ""
    proc idle {msg} { variable last_status; set last_status $msg }
    proc set_status {msg} {}
}

# Mock Controls
namespace eval ::Interactions::Controls {
    variable active_tab "timeline"
    proc get_active_tab {} { variable active_tab; return $active_tab }
}

################################################################################
# Export dispatcher cancel handling
################################################################################

test export_table_cancel {Table export returns early on cancel} -setup {
    variable _mock_save_file_result ""
} -body {
    # Should return silently when user cancels
    ::Interactions::Export::export_table_csv
    set result "ok"
} -result "ok"

test export_timeline_cancel {Timeline export returns early on cancel} -setup {
    variable _mock_save_file_result ""
} -body {
    ::Interactions::Export::export_timeline_csv
    set result "ok"
} -result "ok"

################################################################################
# Export with actual data
################################################################################

test export_table_with_data {Table export succeeds with data} -setup {
    reset_all
    ::Interactions::Data::store interactions [make_sample_interactions]
    variable _mock_save_file_result [file join [file dirname [info script]] "_test_export_mgr.csv"]
} -body {
    ::Interactions::Export::export_table_csv
    set exists [file exists $_mock_save_file_result]
    set exists
} -cleanup {
    catch {file delete $_mock_save_file_result}
} -result 1

test export_timeline_with_data {Timeline export succeeds with data} -setup {
    reset_all
    ::Interactions::Data::store timeline_hbonds {3 4 5}
    ::Interactions::Data::store timeline_salt {1 1 2}
    ::Interactions::Data::store timeline_contacts {2 3 2}
    variable _mock_save_file_result [file join [file dirname [info script]] "_test_export_tl_mgr.csv"]
} -body {
    ::Interactions::Export::export_timeline_csv
    file exists $_mock_save_file_result
} -cleanup {
    catch {file delete $_mock_save_file_result}
} -result 1

################################################################################
# Export error handling
################################################################################

test export_table_empty_shows_messagebox {Table export on empty data shows error} -setup {
    reset_all
    variable _mock_save_file_result [file join [file dirname [info script]] "_test_export_err.csv"]
    set ::MockVMD::last_messagebox {}
} -body {
    ::Interactions::Export::export_table_csv
    # Should have shown a messagebox error
    expr {[llength $::MockVMD::last_messagebox] > 0}
} -cleanup {
    catch {file delete $_mock_save_file_result}
} -result 1

test export_svg_unsupported_tab {SVG export errors for unsupported tab} -setup {
    set ::Interactions::Controls::active_tab "table"
    variable _mock_save_file_result [file join [file dirname [info script]] "_test_export_svg.svg"]
    set ::MockVMD::last_messagebox {}
} -body {
    ::Interactions::Export::export_svg
    # Should have shown an error about unsupported tab
    expr {[llength $::MockVMD::last_messagebox] > 0}
} -cleanup {
    catch {file delete $_mock_save_file_result}
} -result 1

################################################################################
# Status bar update after successful export
################################################################################

test export_status_updated {Status bar updated after successful export} -setup {
    reset_all
    ::Interactions::Data::store interactions [make_sample_interactions]
    variable _mock_save_file_result [file join [file dirname [info script]] "_test_export_status.csv"]
    set ::Interactions::StatusBar::last_status ""
} -body {
    ::Interactions::Export::export_table_csv
    string match "Exported to*" $::Interactions::StatusBar::last_status
} -cleanup {
    catch {file delete $_mock_save_file_result}
} -result 1

# ---- Run all tests ----
cleanupTests
