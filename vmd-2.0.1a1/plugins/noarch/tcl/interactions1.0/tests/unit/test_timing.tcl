################################################################################
# Unit Tests: Timing Module
# Tests timer operations, reporting, and measure helper
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Timing Module Tests ===\n"

# ---- Enable / Disable ----

test timing_default_disabled {Timing is disabled by default} -body {
    ::Interactions::Timing::is_enabled
} -result 0

test timing_enable {Enable turns on timing} -body {
    ::Interactions::Timing::enable
    ::Interactions::Timing::is_enabled
} -cleanup {
    ::Interactions::Timing::disable
} -result 1

test timing_disable {Disable turns off timing} -body {
    ::Interactions::Timing::enable
    ::Interactions::Timing::disable
    ::Interactions::Timing::is_enabled
} -result 0

# ---- Basic Timer Operations ----

test timing_start_stop_records {start/stop records a timer} -setup {
    ::Interactions::Timing::enable
    ::Interactions::Timing::reset
} -body {
    ::Interactions::Timing::start TEST_TIMER
    # Small sleep to ensure nonzero time
    after 10
    ::Interactions::Timing::stop TEST_TIMER
    lassign [::Interactions::Timing::get TEST_TIMER] ms count
    expr {$count == 1}
} -cleanup {
    ::Interactions::Timing::disable
} -result 1

test timing_accumulated {Multiple start/stop accumulates} -setup {
    ::Interactions::Timing::enable
    ::Interactions::Timing::reset
} -body {
    ::Interactions::Timing::start TEST_TIMER
    after 5
    ::Interactions::Timing::stop TEST_TIMER
    ::Interactions::Timing::start TEST_TIMER
    after 5
    ::Interactions::Timing::stop TEST_TIMER
    lassign [::Interactions::Timing::get TEST_TIMER] ms count
    expr {$count == 2}
} -cleanup {
    ::Interactions::Timing::disable
} -result 1

test timing_get_nonexistent {get unknown timer returns 0.0 0} -body {
    ::Interactions::Timing::get NONEXISTENT
} -result {0.0 0}

test timing_disabled_noop {start/stop are no-ops when disabled} -setup {
    ::Interactions::Timing::disable
    ::Interactions::Timing::reset
} -body {
    ::Interactions::Timing::start TEST_TIMER
    after 10
    ::Interactions::Timing::stop TEST_TIMER
    ::Interactions::Timing::get TEST_TIMER
} -result {0.0 0}

# ---- Reset ----

test timing_reset_clears {reset clears all timers} -setup {
    ::Interactions::Timing::enable
    ::Interactions::Timing::start FOO
    ::Interactions::Timing::stop FOO
} -body {
    ::Interactions::Timing::reset
    ::Interactions::Timing::get FOO
} -cleanup {
    ::Interactions::Timing::disable
} -result {0.0 0}

# ---- Measure (block timing) ----

test timing_measure_returns_result {measure returns script result} -setup {
    ::Interactions::Timing::enable
    ::Interactions::Timing::reset
} -body {
    ::Interactions::Timing::measure CALC { expr {2 + 3} }
} -cleanup {
    ::Interactions::Timing::disable
} -result 5

test timing_measure_records_timer {measure records timing data} -setup {
    ::Interactions::Timing::enable
    ::Interactions::Timing::reset
} -body {
    ::Interactions::Timing::measure CALC { expr {2 + 3} }
    lassign [::Interactions::Timing::get CALC] ms count
    expr {$count == 1}
} -cleanup {
    ::Interactions::Timing::disable
} -result 1

test timing_measure_disabled_still_runs {measure runs script even when disabled} -setup {
    ::Interactions::Timing::disable
    ::Interactions::Timing::reset
} -body {
    ::Interactions::Timing::measure CALC { expr {7 * 6} }
} -result 42

# ---- Report ----

test timing_report_disabled {Report when disabled returns message} -setup {
    ::Interactions::Timing::disable
} -body {
    ::Interactions::Timing::report
} -result "Timing is disabled"

test timing_report_enabled {Report when enabled returns formatted string} -setup {
    ::Interactions::Timing::enable
    ::Interactions::Timing::reset
    ::Interactions::Timing::start TOTAL_TRAJECTORY
    ::Interactions::Timing::stop TOTAL_TRAJECTORY
} -body {
    set report [::Interactions::Timing::report]
    string match "*Timing Report*" $report
} -cleanup {
    ::Interactions::Timing::disable
} -result 1

# ---- Summary ----

test timing_summary_disabled {Summary when disabled returns empty} -setup {
    ::Interactions::Timing::disable
} -body {
    ::Interactions::Timing::summary
} -result ""

test timing_summary_no_total {Summary without TOTAL_TRAJECTORY returns empty} -setup {
    ::Interactions::Timing::enable
    ::Interactions::Timing::reset
} -body {
    ::Interactions::Timing::summary
} -cleanup {
    ::Interactions::Timing::disable
} -result ""

test timing_summary_with_data {Summary with data includes total} -setup {
    ::Interactions::Timing::enable
    ::Interactions::Timing::reset
    ::Interactions::Timing::start TOTAL_TRAJECTORY
    after 10
    ::Interactions::Timing::stop TOTAL_TRAJECTORY
} -body {
    set summary [::Interactions::Timing::summary]
    string match "Total: *s" $summary
} -cleanup {
    ::Interactions::Timing::disable
} -result 1

# ---- Run all tests ----
cleanupTests
