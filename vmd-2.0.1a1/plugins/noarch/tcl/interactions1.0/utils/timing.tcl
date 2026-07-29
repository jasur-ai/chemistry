################################################################################
# Timing Utility Module
# Performance measurement for identifying bottlenecks
################################################################################

namespace eval ::Interactions::Timing {
    # Timer storage: name -> {start_time accumulated_ms call_count}
    variable timers
    array set timers {}

    # Currently running timers (for nested timing)
    variable running
    array set running {}

    # Whether timing is enabled
    variable enabled 0
}

################################################################################
# Timer Control
################################################################################

proc ::Interactions::Timing::enable {} {
    variable enabled
    set enabled 1
}

proc ::Interactions::Timing::disable {} {
    variable enabled
    set enabled 0
}

proc ::Interactions::Timing::is_enabled {} {
    variable enabled
    return $enabled
}

proc ::Interactions::Timing::reset {} {
    variable timers
    variable running
    array unset timers
    array unset running
    array set timers {}
    array set running {}
}

################################################################################
# Timer Operations
################################################################################

proc ::Interactions::Timing::start {name} {
    variable enabled
    variable timers
    variable running

    if {!$enabled} return

    # Initialize timer if needed
    if {![info exists timers($name)]} {
        set timers($name) [list 0.0 0]  ;# {accumulated_ms call_count}
    }

    # Record start time (milliseconds)
    set running($name) [clock microseconds]
}

proc ::Interactions::Timing::stop {name} {
    variable enabled
    variable timers
    variable running

    if {!$enabled} return

    if {![info exists running($name)]} {
        puts "Warning: Timer '$name' was not started"
        return
    }

    # Calculate elapsed time
    set end_time [clock microseconds]
    set start_time $running($name)
    set elapsed_ms [expr {($end_time - $start_time) / 1000.0}]

    # Accumulate
    lassign $timers($name) accumulated count
    set timers($name) [list [expr {$accumulated + $elapsed_ms}] [expr {$count + 1}]]

    # Clear running state
    unset running($name)
}

proc ::Interactions::Timing::get {name} {
    variable timers

    if {![info exists timers($name)]} {
        return [list 0.0 0]
    }
    return $timers($name)
}

################################################################################
# Convenience: Time a block of code
################################################################################

proc ::Interactions::Timing::measure {name script} {
    variable enabled

    if {!$enabled} {
        return [uplevel 1 $script]
    }

    start $name
    try {
        set result [uplevel 1 $script]
    } finally {
        stop $name
    }

    return $result
}

################################################################################
# Reporting
################################################################################

proc ::Interactions::Timing::report {} {
    variable timers
    variable enabled

    if {!$enabled} {
        return "Timing is disabled"
    }

    set lines {}
    lappend lines ""
    lappend lines "=== Interactions Analysis Timing Report ==="
    lappend lines ""

    # Get total time if available
    set total_ms 0.0
    set total_frames 0
    if {[info exists timers(TOTAL_TRAJECTORY)]} {
        lassign $timers(TOTAL_TRAJECTORY) total_ms total_frames
    }

    if {$total_ms > 0} {
        set total_sec [expr {$total_ms / 1000.0}]
        lappend lines [format "Total analysis time: %.2fs" $total_sec]
        if {$total_frames > 0} {
            lappend lines [format "Frames analyzed: %d (%.1fms/frame avg)" \
                $total_frames [expr {$total_ms / $total_frames}]]
        }
        lappend lines ""
    }

    lappend lines "Breakdown by operation:"
    lappend lines [format "  %-28s %10s %8s %10s %12s" "Operation" "Total(ms)" "%" "Calls" "Avg(ms)"]
    lappend lines [string repeat "-" 75]

    # Define display order and hierarchy
    set operations {
        {SELECTION_UPDATE "Selection updates" 0}
        {HBONDS_TOTAL "H-bond detection" 0}
        {MEASURE_HBONDS "  - measure hbonds" 1}
        {HBONDS_POSTPROCESS "  - post-processing" 1}
        {SALT_TOTAL "Salt bridge detection" 0}
        {MEASURE_SALT_CONTACTS "  - measure contacts" 1}
        {SALT_POSTPROCESS "  - post-processing" 1}
        {CONTACTS_TOTAL "Contact detection" 0}
        {MEASURE_CONTACTS "  - measure contacts" 1}
        {CONTACTS_POSTPROCESS "  - post-processing" 1}
        {ACCUMULATION "Result accumulation" 0}
    }

    foreach op $operations {
        lassign $op key label indent

        if {![info exists timers($key)]} continue

        lassign $timers($key) ms count
        if {$ms == 0 && $count == 0} continue

        set pct 0.0
        if {$total_ms > 0} {
            set pct [expr {100.0 * $ms / $total_ms}]
        }

        set avg 0.0
        if {$count > 0} {
            set avg [expr {$ms / $count}]
        }

        lappend lines [format "  %-28s %10.1f %7.1f%% %10d %12.2f" \
            $label $ms $pct $count $avg]
    }

    lappend lines [string repeat "=" 75]
    lappend lines ""

    return [join $lines "\n"]
}

proc ::Interactions::Timing::print_report {} {
    puts [report]
}

proc ::Interactions::Timing::summary {} {
    # Return a short one-line summary for status bar
    variable timers
    variable enabled

    if {!$enabled} {
        return ""
    }

    if {![info exists timers(TOTAL_TRAJECTORY)]} {
        return ""
    }

    lassign $timers(TOTAL_TRAJECTORY) total_ms count
    set total_sec [expr {$total_ms / 1000.0}]

    set parts {}

    if {[info exists timers(HBONDS_TOTAL)]} {
        lassign $timers(HBONDS_TOTAL) ms cnt
        if {$ms > 0} {
            lappend parts [format "HB:%.1fs" [expr {$ms/1000.0}]]
        }
    }

    if {[info exists timers(SALT_TOTAL)]} {
        lassign $timers(SALT_TOTAL) ms cnt
        if {$ms > 0} {
            lappend parts [format "Salt:%.1fs" [expr {$ms/1000.0}]]
        }
    }

    if {[info exists timers(CONTACTS_TOTAL)]} {
        lassign $timers(CONTACTS_TOTAL) ms cnt
        if {$ms > 0} {
            lappend parts [format "Cont:%.1fs" [expr {$ms/1000.0}]]
        }
    }

    if {[llength $parts] > 0} {
        return [format "Total: %.1fs (%s)" $total_sec [join $parts ", "]]
    }

    return [format "Total: %.1fs" $total_sec]
}

puts "Interactions::Timing module loaded"
