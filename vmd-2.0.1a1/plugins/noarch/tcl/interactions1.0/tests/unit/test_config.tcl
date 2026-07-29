################################################################################
# Unit Tests: Configuration Module
# Tests accessors, modifiers, frame ranges, and fingerprinting
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Configuration Module Tests ===\n"

# ---- Basic Accessors ----

test config_get_default_hbondDist {Default hbondDist is 3.5} -setup {
    reset_config
} -body {
    ::Interactions::Config::get hbondDist
} -result 3.5

test config_get_default_hbondAngle {Default hbondAngle is 120} -setup {
    reset_config
} -body {
    ::Interactions::Config::get hbondAngle
} -result 120

test config_get_default_saltDist {Default saltDist is 4.0} -setup {
    reset_config
} -body {
    ::Interactions::Config::get saltDist
} -result 4.0

test config_get_default_contactDist {Default contactDist is 4.5} -setup {
    reset_config
} -body {
    ::Interactions::Config::get contactDist
} -result 4.5

test config_get_default_analysisMode {Default analysisMode is current} -setup {
    reset_config
} -body {
    ::Interactions::Config::get analysisMode
} -result "current"

test config_get_default_selfMode {Default selfMode is 0} -setup {
    reset_config
} -body {
    ::Interactions::Config::get selfMode
} -result 0

test config_get_default_showHbonds {Default showHbonds is 1} -setup {
    reset_config
} -body {
    ::Interactions::Config::get showHbonds
} -result 1

test config_get_default_selectionA {Default selectionA is protein} -setup {
    reset_config
} -body {
    ::Interactions::Config::get selectionA
} -result "protein"

test config_get_default_persistenceMin {Default persistenceMin is 0.0} -setup {
    reset_config
} -body {
    ::Interactions::Config::get persistenceMin
} -result 0.0

test config_get_default_persistenceMax {Default persistenceMax is 100.0} -setup {
    reset_config
} -body {
    ::Interactions::Config::get persistenceMax
} -result 100.0

test config_get_nonexistent {Non-existent key returns empty string} -setup {
    reset_config
} -body {
    ::Interactions::Config::get nonExistentKey
} -result ""

# ---- Set and Get Round-Trip ----

test config_setval_roundtrip {setval then get returns same value} -setup {
    reset_config
} -body {
    ::Interactions::Config::setval hbondDist 5.0
    ::Interactions::Config::get hbondDist
} -result 5.0

test config_setval_string {setval works with strings} -setup {
    reset_config
} -body {
    ::Interactions::Config::setval selectionA "resname ALA"
    ::Interactions::Config::get selectionA
} -result "resname ALA"

# ---- Exists ----

test config_exists_yes {exists returns 1 for known key} -setup {
    reset_config
} -body {
    ::Interactions::Config::exists hbondDist
} -result 1

test config_exists_no {exists returns 0 for unknown key} -setup {
    reset_config
} -body {
    ::Interactions::Config::exists fakeSetting
} -result 0

# ---- Reset Defaults ----

test config_reset_defaults {reset_defaults restores original values} -setup {
    ::Interactions::Config::setval hbondDist 99.0
    ::Interactions::Config::setval selectionA "water"
} -body {
    ::Interactions::Config::reset_defaults
    list [::Interactions::Config::get hbondDist] [::Interactions::Config::get selectionA]
} -result {3.5 protein}

# ---- Bulk Operations ----

test config_get_all {get_all returns dict-like list} -setup {
    reset_config
} -body {
    set all [::Interactions::Config::get_all]
    expr {[llength $all] > 0 && [llength $all] % 2 == 0}
} -result 1

test config_set_all {set_all applies multiple values} -setup {
    reset_config
} -body {
    ::Interactions::Config::set_all {hbondDist 7.0 saltDist 8.0}
    list [::Interactions::Config::get hbondDist] [::Interactions::Config::get saltDist]
} -result {7.0 8.0}

# ---- Selection Modifiers ----

test modifier_none {No modifier returns base selection} -setup {
    reset_config
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval selectionModifierA "none"
} -body {
    ::Interactions::Config::get_active_selection_a
} -result "protein"

test modifier_backbone {Backbone modifier appends and backbone} -setup {
    reset_config
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval selectionModifierA "backbone"
} -body {
    ::Interactions::Config::get_active_selection_a
} -result "(protein) and backbone"

test modifier_sidechain {Sidechain modifier appends and sidechain} -setup {
    reset_config
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval selectionModifierA "sidechain"
} -body {
    ::Interactions::Config::get_active_selection_a
} -result "(protein) and sidechain"

test modifier_heavy {Heavy modifier appends and noh} -setup {
    reset_config
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval selectionModifierA "heavy"
} -body {
    ::Interactions::Config::get_active_selection_a
} -result "(protein) and noh"

test modifier_ca {CA modifier appends and name CA} -setup {
    reset_config
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval selectionModifierA "ca"
} -body {
    ::Interactions::Config::get_active_selection_a
} -result "(protein) and name CA"

test modifier_empty_base {Empty base returns empty regardless of modifier} -setup {
    reset_config
    ::Interactions::Config::setval selectionA ""
    ::Interactions::Config::setval selectionModifierA "backbone"
} -body {
    ::Interactions::Config::get_active_selection_a
} -result ""

# ---- Selection B in self mode ----

test selB_self_mode_returns_selA {Self mode: selB returns same as selA} -setup {
    reset_config
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 1
    ::Interactions::Config::setval selectionModifierA "none"
} -body {
    ::Interactions::Config::get_active_selection_b
} -result "chain A"

test selB_normal_mode {Normal mode: selB returns selB text} -setup {
    reset_config
    ::Interactions::Config::setval selectionA "chain A"
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierB "none"
} -body {
    ::Interactions::Config::get_active_selection_b
} -result "chain B"

test selB_modifier_applied {Selection B modifier applied correctly} -setup {
    reset_config
    ::Interactions::Config::setval selectionB "chain B"
    ::Interactions::Config::setval selfMode 0
    ::Interactions::Config::setval selectionModifierB "backbone"
} -body {
    ::Interactions::Config::get_active_selection_b
} -result "(chain B) and backbone"

test selB_empty_returns_empty {Empty selB returns empty} -setup {
    reset_config
    ::Interactions::Config::setval selectionB ""
    ::Interactions::Config::setval selfMode 0
} -body {
    ::Interactions::Config::get_active_selection_b
} -result ""

# ---- Frame Range ----

test frame_range_current {Current mode returns current frame twice} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10 frame 3
    ::Interactions::Config::setval analysisMode "current"
} -body {
    ::Interactions::Config::get_frame_range 0
} -result {3 3}

test frame_range_all {All mode returns 0 to numframes-1} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10
    ::Interactions::Config::setval analysisMode "all"
} -body {
    ::Interactions::Config::get_frame_range 0
} -result {0 9}

test frame_range_range_mode {Range mode returns specified range} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 20
    ::Interactions::Config::setval analysisMode "range"
    ::Interactions::Config::setval frameStart 5
    ::Interactions::Config::setval frameEnd 15
} -body {
    ::Interactions::Config::get_frame_range 0
} -result {5 15}

test frame_range_range_clamps {Range mode clamps to valid bounds} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10
    ::Interactions::Config::setval analysisMode "range"
    ::Interactions::Config::setval frameStart 0
    ::Interactions::Config::setval frameEnd 100
} -body {
    ::Interactions::Config::get_frame_range 0
} -result {0 9}

test frame_range_end_negative {End = -1 means last frame} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10
    ::Interactions::Config::setval analysisMode "range"
    ::Interactions::Config::setval frameStart 3
    ::Interactions::Config::setval frameEnd -1
} -body {
    ::Interactions::Config::get_frame_range 0
} -result {3 9}

test frame_range_zero_frames {Zero frames returns 0 0} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 0
    ::Interactions::Config::setval analysisMode "all"
} -body {
    ::Interactions::Config::get_frame_range 0
} -result {0 0}

# ---- Config Fingerprinting ----

test fingerprint_stable {Same settings produce same fingerprint} -setup {
    reset_config
} -body {
    set fp1 [::Interactions::Config::get_config_fingerprint]
    set fp2 [::Interactions::Config::get_config_fingerprint]
    expr {$fp1 eq $fp2}
} -result 1

test fingerprint_changes_on_cutoff {Fingerprint changes when cutoff changes} -setup {
    reset_config
} -body {
    set fp1 [::Interactions::Config::get_config_fingerprint]
    ::Interactions::Config::setval hbondDist 5.0
    set fp2 [::Interactions::Config::get_config_fingerprint]
    expr {$fp1 ne $fp2}
} -result 1

test fingerprint_changes_on_selection {Fingerprint changes when selection changes} -setup {
    reset_config
} -body {
    set fp1 [::Interactions::Config::get_config_fingerprint]
    ::Interactions::Config::setval selectionA "chain A"
    set fp2 [::Interactions::Config::get_config_fingerprint]
    expr {$fp1 ne $fp2}
} -result 1

test fingerprint_changes_on_mode {Fingerprint changes when analysis mode changes} -setup {
    reset_config
} -body {
    set fp1 [::Interactions::Config::get_config_fingerprint]
    ::Interactions::Config::setval analysisMode "all"
    set fp2 [::Interactions::Config::get_config_fingerprint]
    expr {$fp1 ne $fp2}
} -result 1

# ---- Config Change Detection ----

test config_changed_no_previous {No previous config = changed} -setup {
    reset_config
    ::Interactions::Config::clear_config_cache "interactions"
} -body {
    lindex [::Interactions::Config::check_config_changed "interactions"] 0
} -result 1

test config_changed_after_mark {Same config after mark = not changed} -setup {
    reset_config
    ::Interactions::Config::mark_config_calculated "interactions"
} -body {
    lindex [::Interactions::Config::check_config_changed "interactions"] 0
} -result 0

test config_changed_after_modification {Modified config after mark = changed} -setup {
    reset_config
    ::Interactions::Config::mark_config_calculated "interactions"
    ::Interactions::Config::setval hbondDist 9.0
} -body {
    lindex [::Interactions::Config::check_config_changed "interactions"] 0
} -result 1

# ---- Cutoff Accessors ----

test hbond_cutoffs {get_hbond_cutoffs returns dist and angle} -setup {
    reset_config
} -body {
    ::Interactions::Config::get_hbond_cutoffs
} -result {3.5 120}

test salt_cutoff {get_salt_cutoff returns saltDist} -setup {
    reset_config
} -body {
    ::Interactions::Config::get_salt_cutoff
} -result 4.0

test contact_cutoff {get_contact_cutoff returns contactDist} -setup {
    reset_config
} -body {
    ::Interactions::Config::get_contact_cutoff
} -result 4.5

# ---- Analysis Options Builder ----

test analysis_options_keys {get_analysis_options returns all expected keys} -setup {
    reset_config
} -body {
    set opts [::Interactions::Config::get_analysis_options]
    set keys {}
    foreach {k v} $opts { lappend keys $k }
    lsort $keys
} -result {compute_contacts compute_hbonds compute_salt contact_dist_cutoff hbond_angle_cutoff hbond_dist_cutoff persistence_threshold salt_dist_cutoff}

test analysis_options_values {get_analysis_options returns correct values} -setup {
    reset_config
} -body {
    set opts [::Interactions::Config::get_analysis_options]
    list [dict get $opts compute_hbonds] \
         [dict get $opts hbond_dist_cutoff] \
         [dict get $opts salt_dist_cutoff] \
         [dict get $opts contact_dist_cutoff]
} -result {1 3.5 4.0 4.5}

# ---- Run all tests ----
cleanupTests
