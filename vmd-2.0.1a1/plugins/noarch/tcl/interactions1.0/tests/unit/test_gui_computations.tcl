################################################################################
# P4 GUI Smoke Tests: Pure Computational Functions
# Tests GUI-adjacent pure functions that don't require Tk widgets
# Covers: rolling average, stats, histogram, KDE, sparklines, sorting,
#         pair labels, chain colors, node radius, contrast colors,
#         hydrophobicity coloring
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

# Load GUI tab modules (they only define procs/namespaces, no widgets at load time)
set _gui_tabs_dir [file join $_plugin_dir gui tabs]
source [file join $_gui_tabs_dir timeline_tab.tcl]
source [file join $_gui_tabs_dir histogram_tab.tcl]
source [file join $_gui_tabs_dir table_tab.tcl]
source [file join $_gui_tabs_dir pair_timeline_tab.tcl]
source [file join $_gui_tabs_dir network_tab.tcl]

puts "\n=== GUI Computation Tests (P4) ===\n"

################################################################################
# Rolling Average
################################################################################

test rolling_avg_identity {Window 1 returns original data} -body {
    ::Interactions::Tabs::compute_rolling_average {1 2 3 4 5} 1
} -result {1.0 2.0 3.0 4.0 5.0}

test rolling_avg_full_window {Window = data length averages everything} -body {
    set result [::Interactions::Tabs::compute_rolling_average {2 4 6 8 10} 5]
    # Middle element should be mean of all = 6.0
    format "%.1f" [lindex $result 2]
} -result "6.0"

test rolling_avg_window_3 {Window 3 smooths data} -body {
    set result [::Interactions::Tabs::compute_rolling_average {0 10 0 10 0} 3]
    # Element at index 1: avg of 0,10,0 = 3.33
    # Element at index 2: avg of 10,0,10 = 6.67
    set v1 [format "%.1f" [lindex $result 1]]
    set v2 [format "%.1f" [lindex $result 2]]
    list $v1 $v2
} -result {3.3 6.7}

test rolling_avg_empty {Empty data returns empty} -body {
    ::Interactions::Tabs::compute_rolling_average {} 3
} -result {}

test rolling_avg_single {Single element returns itself} -body {
    ::Interactions::Tabs::compute_rolling_average {5} 3
} -result {5.0}

################################################################################
# Compute Stats
################################################################################

test stats_basic {Basic stats: mean, std, min, max} -body {
    set result [::Interactions::Tabs::compute_stats {2 4 6 8 10}]
    lassign $result mean std min max
    list [format "%.1f" $mean] $min $max
} -result {6.0 2 10}

test stats_single {Single element: no std dev} -body {
    set result [::Interactions::Tabs::compute_stats {5}]
    lassign $result mean std min max
    list [format "%.1f" $mean] [format "%.1f" $std] $min $max
} -result {5.0 0.0 5 5}

test stats_empty {Empty data returns zeros} -body {
    ::Interactions::Tabs::compute_stats {}
} -result {0 0 0 0}

test stats_uniform {Uniform data has zero std} -body {
    set result [::Interactions::Tabs::compute_stats {3 3 3 3}]
    lassign $result mean std min max
    list [format "%.1f" $mean] [format "%.1f" $std]
} -result {3.0 0.0}

################################################################################
# Histogram
################################################################################

test histogram_basic {Basic histogram binning} -body {
    lassign [::Interactions::Tabs::compute_histogram {1 2 3 4 5} 5] counts edges
    # 5 values in 5 bins, each should have 1
    set total 0
    foreach c $counts { incr total $c }
    set total
} -result 5

test histogram_empty {Empty values returns empty} -body {
    ::Interactions::Tabs::compute_histogram {} 10
} -result {{} {}}

test histogram_single_value {Single value handled (expands range)} -body {
    lassign [::Interactions::Tabs::compute_histogram {5.0} 3] counts edges
    # Should have exactly 1 total count
    set total 0
    foreach c $counts { incr total $c }
    list $total [llength $counts]
} -result {1 3}

test histogram_all_same {All identical values handled} -body {
    lassign [::Interactions::Tabs::compute_histogram {3 3 3 3 3} 5] counts edges
    set total 0
    foreach c $counts { incr total $c }
    set total
} -result 5

test histogram_edges_count {Edge count = bins + 1} -body {
    lassign [::Interactions::Tabs::compute_histogram {1 2 3 4 5} 4] counts edges
    list [llength $counts] [llength $edges]
} -result {4 5}

################################################################################
# KDE
################################################################################

test kde_basic {KDE returns x,density pairs} -body {
    set result [::Interactions::Tabs::compute_kde {1 2 3 4 5} 0 6 10]
    # Should be 10 x-values * 2 (x + density) = 20 elements
    llength $result
} -result 20

test kde_single_value {KDE with single value returns empty} -body {
    ::Interactions::Tabs::compute_kde {5.0} 0 10 10
} -result {}

test kde_positive_density {KDE densities are non-negative} -body {
    set result [::Interactions::Tabs::compute_kde {1 2 3 4 5} 0 6 10]
    set all_positive 1
    for {set i 1} {$i < [llength $result]} {incr i 2} {
        if {[lindex $result $i] < 0} {
            set all_positive 0
        }
    }
    set all_positive
} -result 1

test kde_peak_near_cluster {KDE peaks near data cluster} -body {
    set result [::Interactions::Tabs::compute_kde {5 5 5 5 5 5 5 5 1 9} 0 10 21]
    # Find max density
    set max_density 0
    set max_x 0
    for {set i 0} {$i < [llength $result]} {incr i 2} {
        set x [lindex $result $i]
        set d [lindex $result [expr {$i + 1}]]
        if {$d > $max_density} {
            set max_density $d
            set max_x $x
        }
    }
    # Peak should be near 5
    expr {$max_x >= 4 && $max_x <= 6}
} -result 1

################################################################################
# Sparkline Pattern
################################################################################

test sparkline_basic {Sparkline for short vector uses block chars} -body {
    set pattern [::Interactions::Tabs::generate_sparkline_pattern {1 0 1 1 0}]
    string length $pattern
} -result 5

test sparkline_empty {Sparkline for empty vector is empty string} -body {
    ::Interactions::Tabs::generate_sparkline_pattern {}
} -result ""

test sparkline_all_present {All-present vector is all full blocks} -body {
    set pattern [::Interactions::Tabs::generate_sparkline_pattern {1 1 1}]
    # All chars should be \u2588 (full block)
    set all_full 1
    foreach c [split $pattern ""] {
        if {$c ne "\u2588"} { set all_full 0 }
    }
    set all_full
} -result 1

test sparkline_all_absent {All-absent vector is all light blocks} -body {
    set pattern [::Interactions::Tabs::generate_sparkline_pattern {0 0 0}]
    set all_light 1
    foreach c [split $pattern ""] {
        if {$c ne "\u2591"} { set all_light 0 }
    }
    set all_light
} -result 1

################################################################################
# Format Pair Label
################################################################################

test pair_label_basic {Pair label formats correctly} -body {
    set i [dict create resnameA SER residA 10 chainA A resnameB GLU residB 30 chainB B]
    ::Interactions::Tabs::format_pair_label $i
} -result "SER10:A-GLU30:B"

test pair_label_same_chain {Pair label with same chain} -body {
    set i [dict create resnameA ALA residA 5 chainA A resnameB VAL residB 20 chainB A]
    ::Interactions::Tabs::format_pair_label $i
} -result "ALA5:A-VAL20:A"

################################################################################
# Sort Interactions for Timeline
################################################################################

test sort_by_persistence {Sort by persistence descending} -body {
    set interactions [list \
        [dict create type hbond persistence 30.0 key "k1"] \
        [dict create type salt persistence 90.0 key "k2"] \
        [dict create type contact persistence 60.0 key "k3"]]
    set sorted [::Interactions::Tabs::sort_interactions_for_timeline $interactions "persistence"]
    set keys {}
    foreach i $sorted { lappend keys [dict get $i key] }
    set keys
} -result {k2 k3 k1}

test sort_by_first_frame {Sort by first frame ascending} -body {
    set interactions [list \
        [dict create type hbond first_frame 5 persistence 50.0 key "k1"] \
        [dict create type salt first_frame 1 persistence 50.0 key "k2"] \
        [dict create type contact first_frame 3 persistence 50.0 key "k3"]]
    set sorted [::Interactions::Tabs::sort_interactions_for_timeline $interactions "first_frame"]
    set keys {}
    foreach i $sorted { lappend keys [dict get $i key] }
    set keys
} -result {k2 k3 k1}

test sort_by_type {Sort by type: hbond < salt < contact} -body {
    set interactions [list \
        [dict create type contact persistence 50.0 resnameA A residA 1 chainA A resnameB B residB 2 chainB B key "k1"] \
        [dict create type hbond persistence 50.0 resnameA A residA 1 chainA A resnameB B residB 2 chainB B key "k2"] \
        [dict create type salt persistence 50.0 resnameA A residA 1 chainA A resnameB B residB 2 chainB B key "k3"]]
    set sorted [::Interactions::Tabs::sort_interactions_for_timeline $interactions "type"]
    set types {}
    foreach i $sorted { lappend types [dict get $i type] }
    set types
} -result {hbond salt contact}

test sort_by_longest_stretch {Sort by longest stretch descending} -body {
    set interactions [list \
        [dict create type hbond longest_stretch 3 persistence 50.0 key "k1"] \
        [dict create type salt longest_stretch 8 persistence 50.0 key "k2"] \
        [dict create type contact longest_stretch 5 persistence 50.0 key "k3"]]
    set sorted [::Interactions::Tabs::sort_interactions_for_timeline $interactions "longest_stretch"]
    set keys {}
    foreach i $sorted { lappend keys [dict get $i key] }
    set keys
} -result {k2 k3 k1}

test sort_unknown_mode {Unknown sort mode returns original order} -body {
    set interactions [list \
        [dict create type hbond persistence 30.0 key "k1"] \
        [dict create type salt persistence 90.0 key "k2"]]
    set sorted [::Interactions::Tabs::sort_interactions_for_timeline $interactions "unknown_mode"]
    set keys {}
    foreach i $sorted { lappend keys [dict get $i key] }
    set keys
} -result {k1 k2}

################################################################################
# Chain Colors
################################################################################

test chain_color_known {Known chains return specific colors} -body {
    set colorA [::Interactions::Tabs::get_chain_color "A"]
    set colorB [::Interactions::Tabs::get_chain_color "B"]
    list [string match "#*" $colorA] [string match "#*" $colorB] [expr {$colorA ne $colorB}]
} -result {1 1 1}

test chain_color_unknown {Unknown chain returns gray} -body {
    ::Interactions::Tabs::get_chain_color "Z"
} -result "#888888"

################################################################################
# Node Radius (network tab)
################################################################################

test node_radius_fixed {Fixed mode returns constant radius} -body {
    set ::Interactions::Tabs::network_node_size "fixed"
    ::Interactions::Tabs::get_node_radius 5 10
} -result 8

test node_radius_scaled {Scaled mode varies by degree} -body {
    set ::Interactions::Tabs::network_node_size "degree"
    set r_small [::Interactions::Tabs::get_node_radius 1 10]
    set r_large [::Interactions::Tabs::get_node_radius 10 10]
    expr {$r_large > $r_small}
} -result 1

test node_radius_max_degree {Max degree gives max radius} -body {
    set ::Interactions::Tabs::network_node_size "degree"
    set r [::Interactions::Tabs::get_node_radius 10 10]
    # sqrt(1.0) = 1.0, so r = 5 + 15*1 = 20
    format "%.0f" $r
} -result "20"

# ---- Run all tests ----
cleanupTests
