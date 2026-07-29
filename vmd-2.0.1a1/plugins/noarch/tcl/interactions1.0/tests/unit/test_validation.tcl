################################################################################
# Unit Tests: Validation Module
# Tests residue classification, selection validation, and pre-analysis checks
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

puts "\n=== Validation Module Tests ===\n"

# ---- Residue Classification: Charged Positive ----

test charged_positive_ARG {ARG is charged positive} -body {
    ::Interactions::Validation::is_charged_positive ARG
} -result 1

test charged_positive_LYS {LYS is charged positive} -body {
    ::Interactions::Validation::is_charged_positive LYS
} -result 1

test charged_positive_HIS {HIS is charged positive} -body {
    ::Interactions::Validation::is_charged_positive HIS
} -result 1

test charged_positive_ALA {ALA is not charged positive} -body {
    ::Interactions::Validation::is_charged_positive ALA
} -result 0

test charged_positive_GLU {GLU is not charged positive} -body {
    ::Interactions::Validation::is_charged_positive GLU
} -result 0

# ---- Residue Classification: Charged Negative ----

test charged_negative_ASP {ASP is charged negative} -body {
    ::Interactions::Validation::is_charged_negative ASP
} -result 1

test charged_negative_GLU {GLU is charged negative} -body {
    ::Interactions::Validation::is_charged_negative GLU
} -result 1

test charged_negative_LYS {LYS is not charged negative} -body {
    ::Interactions::Validation::is_charged_negative LYS
} -result 0

test charged_negative_ALA {ALA is not charged negative} -body {
    ::Interactions::Validation::is_charged_negative ALA
} -result 0

# ---- Residue Classification: is_charged ----

test is_charged_ARG {ARG is charged} -body {
    ::Interactions::Validation::is_charged ARG
} -result 1

test is_charged_ASP {ASP is charged} -body {
    ::Interactions::Validation::is_charged ASP
} -result 1

test is_charged_ALA {ALA is not charged} -body {
    ::Interactions::Validation::is_charged ALA
} -result 0

# ---- Residue Classification: Polar ----

test polar_SER {SER is polar} -body {
    ::Interactions::Validation::is_polar SER
} -result 1

test polar_THR {THR is polar} -body {
    ::Interactions::Validation::is_polar THR
} -result 1

test polar_ASN {ASN is polar} -body {
    ::Interactions::Validation::is_polar ASN
} -result 1

test polar_charged_are_polar {Charged residues count as polar} -body {
    list [::Interactions::Validation::is_polar ARG] \
         [::Interactions::Validation::is_polar ASP] \
         [::Interactions::Validation::is_polar GLU]
} -result {1 1 1}

test polar_ALA {ALA is not polar} -body {
    ::Interactions::Validation::is_polar ALA
} -result 0

test polar_VAL {VAL is not polar} -body {
    ::Interactions::Validation::is_polar VAL
} -result 0

# ---- Residue Classification: Hydrophobic ----

test hydrophobic_ALA {ALA is hydrophobic} -body {
    ::Interactions::Validation::is_hydrophobic ALA
} -result 1

test hydrophobic_VAL {VAL is hydrophobic} -body {
    ::Interactions::Validation::is_hydrophobic VAL
} -result 1

test hydrophobic_LEU {LEU is hydrophobic} -body {
    ::Interactions::Validation::is_hydrophobic LEU
} -result 1

test hydrophobic_ILE {ILE is hydrophobic} -body {
    ::Interactions::Validation::is_hydrophobic ILE
} -result 1

test hydrophobic_PRO {PRO is hydrophobic} -body {
    ::Interactions::Validation::is_hydrophobic PRO
} -result 1

test hydrophobic_GLY {GLY is hydrophobic} -body {
    ::Interactions::Validation::is_hydrophobic GLY
} -result 1

test hydrophobic_SER {SER is not hydrophobic} -body {
    ::Interactions::Validation::is_hydrophobic SER
} -result 0

# ---- Residue Classification: Aromatic ----

test aromatic_PHE {PHE is aromatic} -body {
    ::Interactions::Validation::is_aromatic PHE
} -result 1

test aromatic_TYR {TYR is aromatic} -body {
    ::Interactions::Validation::is_aromatic TYR
} -result 1

test aromatic_TRP {TRP is aromatic} -body {
    ::Interactions::Validation::is_aromatic TRP
} -result 1

test aromatic_HIS {HIS is aromatic} -body {
    ::Interactions::Validation::is_aromatic HIS
} -result 1

test aromatic_ALA {ALA is not aromatic} -body {
    ::Interactions::Validation::is_aromatic ALA
} -result 0

# ---- H-bond donors/acceptors ----

test hbond_donor_SER {SER can donate H-bond} -body {
    ::Interactions::Validation::can_donate_hbond SER
} -result 1

test hbond_donor_LYS {LYS can donate H-bond} -body {
    ::Interactions::Validation::can_donate_hbond LYS
} -result 1

test hbond_donor_TRP {TRP can donate H-bond} -body {
    ::Interactions::Validation::can_donate_hbond TRP
} -result 1

test hbond_donor_ALA {ALA cannot donate H-bond} -body {
    ::Interactions::Validation::can_donate_hbond ALA
} -result 0

test hbond_acceptor_ASP {ASP can accept H-bond} -body {
    ::Interactions::Validation::can_accept_hbond ASP
} -result 1

test hbond_acceptor_GLU {GLU can accept H-bond} -body {
    ::Interactions::Validation::can_accept_hbond GLU
} -result 1

test hbond_acceptor_SER {SER can accept H-bond} -body {
    ::Interactions::Validation::can_accept_hbond SER
} -result 1

test hbond_acceptor_ALA {ALA cannot accept H-bond} -body {
    ::Interactions::Validation::can_accept_hbond ALA
} -result 0

# ---- Contact Classification ----

test classify_polar_polar {Two polar residues -> polar contact} -body {
    ::Interactions::Validation::classify_contact SER THR
} -result "polar"

test classify_polar_charged {Polar + charged -> polar contact} -body {
    ::Interactions::Validation::classify_contact SER ASP
} -result "polar"

test classify_charged_charged {Two charged -> polar contact} -body {
    ::Interactions::Validation::classify_contact ARG GLU
} -result "polar"

test classify_apolar_apolar {Two hydrophobic -> apolar contact} -body {
    ::Interactions::Validation::classify_contact ALA VAL
} -result "apolar"

test classify_apolar_apolar_LEU_ILE {LEU + ILE -> apolar contact} -body {
    ::Interactions::Validation::classify_contact LEU ILE
} -result "apolar"

test classify_mixed_1 {Polar + hydrophobic -> mixed contact} -body {
    ::Interactions::Validation::classify_contact ALA SER
} -result "mixed"

test classify_mixed_2 {Hydrophobic + charged -> mixed contact} -body {
    ::Interactions::Validation::classify_contact VAL ARG
} -result "mixed"

# ---- Salt Bridge Formation ----

test salt_bridge_ASP_LYS {ASP-LYS can form salt bridge} -body {
    ::Interactions::Validation::can_form_salt_bridge ASP LYS
} -result 1

test salt_bridge_GLU_ARG {GLU-ARG can form salt bridge} -body {
    ::Interactions::Validation::can_form_salt_bridge GLU ARG
} -result 1

test salt_bridge_LYS_ASP {LYS-ASP can form salt bridge (reverse)} -body {
    ::Interactions::Validation::can_form_salt_bridge LYS ASP
} -result 1

test salt_bridge_ARG_GLU {ARG-GLU can form salt bridge (reverse)} -body {
    ::Interactions::Validation::can_form_salt_bridge ARG GLU
} -result 1

test salt_bridge_ASP_HIS {ASP-HIS can form salt bridge} -body {
    ::Interactions::Validation::can_form_salt_bridge ASP HIS
} -result 1

test salt_bridge_ALA_GLY {ALA-GLY cannot form salt bridge} -body {
    ::Interactions::Validation::can_form_salt_bridge ALA GLY
} -result 0

test salt_bridge_same_charge_pos {Two positive cannot form salt bridge} -body {
    ::Interactions::Validation::can_form_salt_bridge ARG LYS
} -result 0

test salt_bridge_same_charge_neg {Two negative cannot form salt bridge} -body {
    ::Interactions::Validation::can_form_salt_bridge ASP GLU
} -result 0

test salt_bridge_neutral {Two neutral cannot form salt bridge} -body {
    ::Interactions::Validation::can_form_salt_bridge SER THR
} -result 0

# ---- Selection Validation (uses mock VMD) ----

test validate_empty_selection {Empty selection returns invalid} -setup {
    reset_all
} -body {
    set result [::Interactions::Validation::validate_selection ""]
    dict get $result valid
} -result 0

test validate_empty_selection_message {Empty selection message} -setup {
    reset_all
} -body {
    set result [::Interactions::Validation::validate_selection ""]
    dict get $result message
} -result "Empty selection"

test validate_valid_selection {Valid selection returns valid} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10
} -body {
    set result [::Interactions::Validation::validate_selection "protein" 0]
    dict get $result valid
} -result 1

test validate_selection_atom_count {Valid selection returns atom count} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10
} -body {
    set result [::Interactions::Validation::validate_selection "protein" 0]
    dict get $result atoms
} -result 50

# ---- Pre-Analysis Validation ----

test validate_before_no_molecule {No molecule returns 0} -setup {
    reset_all
    set ::MockVMD::top_molid -1
} -body {
    ::Interactions::Validation::validate_before_analysis
} -result 0

test validate_before_empty_selA {Empty selection A returns 0} -setup {
    reset_all
    ::Interactions::Config::setval selectionA ""
} -body {
    ::Interactions::Validation::validate_before_analysis
} -result 0

test validate_before_bad_hbond_cutoff {H-bond cutoff <= 0 returns 0} -setup {
    reset_all
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval hbondDist 0.0
} -body {
    ::Interactions::Validation::validate_before_analysis
} -result 0

test validate_before_bad_hbond_cutoff_high {H-bond cutoff > 10 returns 0} -setup {
    reset_all
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval hbondDist 11.0
} -body {
    ::Interactions::Validation::validate_before_analysis
} -result 0

test validate_before_bad_salt_cutoff {Salt cutoff <= 0 returns 0} -setup {
    reset_all
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval saltDist -1.0
} -body {
    ::Interactions::Validation::validate_before_analysis
} -result 0

test validate_before_bad_contact_cutoff {Contact cutoff > 15 returns 0} -setup {
    reset_all
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval contactDist 20.0
} -body {
    ::Interactions::Validation::validate_before_analysis
} -result 0

test validate_before_no_frames {Zero frames returns 0} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 0
    ::Interactions::Config::setval selectionA "protein"
} -body {
    ::Interactions::Validation::validate_before_analysis
} -result 0

test validate_before_valid {Valid configuration returns 1} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval selfMode 1
} -body {
    ::Interactions::Validation::validate_before_analysis
} -result 1

test validate_before_range_start_too_high {Frame start >= numframes returns 0} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval selfMode 1
    ::Interactions::Config::setval analysisMode "range"
    ::Interactions::Config::setval frameStart 15
} -body {
    ::Interactions::Validation::validate_before_analysis
} -result 0

test validate_before_range_end_lt_start {Frame end < start returns 0} -setup {
    reset_all
    ::MockVMD::add_molecule 0 numframes 10
    ::Interactions::Config::setval selectionA "protein"
    ::Interactions::Config::setval selfMode 1
    ::Interactions::Config::setval analysisMode "range"
    ::Interactions::Config::setval frameStart 5
    ::Interactions::Config::setval frameEnd 2
} -body {
    ::Interactions::Validation::validate_before_analysis
} -result 0

# ---- Run all tests ----
cleanupTests
