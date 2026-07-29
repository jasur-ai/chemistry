################################################################################
# Analysis Module
# Core interaction detection algorithms (H-bonds, Salt bridges, Contacts)
# Optimized for trajectory analysis in VMD
#
# H-bond detection follows the pattern of VMD's hbonds plugin by JC Gumbart
################################################################################

namespace eval ::Interactions::Analysis {
    variable debug 0
}

################################################################################
# Timing Helpers
################################################################################

proc ::Interactions::Analysis::init_timing {} {
    # Initialize timing if enabled in config
    if {[::Interactions::Config::get showTiming]} {
        ::Interactions::Timing::enable
        ::Interactions::Timing::reset
    } else {
        ::Interactions::Timing::disable
    }
}

proc ::Interactions::Analysis::finish_timing {} {
    # Print timing report if enabled
    if {[::Interactions::Timing::is_enabled]} {
        ::Interactions::Timing::print_report
    }
}

################################################################################
# Batch Atom Info Lookup Helpers
################################################################################

# Module-level cache for static atom properties (resid, chain, resname, name, segname)
# These don't change across frames, so we build once and reuse
variable ::Interactions::Analysis::static_atom_cache
array set ::Interactions::Analysis::static_atom_cache {}
variable ::Interactions::Analysis::cache_molid -1

proc ::Interactions::Analysis::build_static_atom_cache {molid selA selB twoSelections} {
    # Build a cache of STATIC atom properties (resid, chain, resname, name, segname)
    # These don't change across frames, so we only build this ONCE per analysis run
    # Returns dict: index -> {resid chain resname name segname}

    variable static_atom_cache
    variable cache_molid

    # Clear old cache
    array unset static_atom_cache
    array set static_atom_cache {}
    set cache_molid $molid

    # Get static data from selection A (no coordinates - they change per frame)
    # Include segname for coloring options
    set dataA [$selA get {index resid chain resname name segname}]
    foreach row $dataA {
        lassign $row idx resid chain resname name segname
        set static_atom_cache($idx) [list $resid $chain $resname $name $segname]
    }

    # Get data from selection B if different
    if {$twoSelections} {
        set dataB [$selB get {index resid chain resname name segname}]
        foreach row $dataB {
            lassign $row idx resid chain resname name segname
            if {![info exists static_atom_cache($idx)]} {
                set static_atom_cache($idx) [list $resid $chain $resname $name $segname]
            }
        }
    }
}

proc ::Interactions::Analysis::get_static_atom_info {idx} {
    # Get cached static atom info (resid, chain, resname, name, segname)
    # Returns list: {resid chain resname name segname}
    variable static_atom_cache

    if {[info exists static_atom_cache($idx)]} {
        return $static_atom_cache($idx)
    }
    return {}
}

proc ::Interactions::Analysis::clear_atom_cache {} {
    variable static_atom_cache
    variable cache_molid
    array unset static_atom_cache
    array set static_atom_cache {}
    set cache_molid -1
}

################################################################################
# Main Analysis Entry Points
################################################################################

proc ::Interactions::Analysis::analyze_single_frame {molid frame} {
    # Analyze interactions for a single frame
    # Returns dict with: hbonds, saltbridges, contacts, all_interactions

    variable debug

    set selTextA [::Interactions::Config::get_active_selection_a]
    set selTextB [::Interactions::Config::get_active_selection_b]
    set selfMode [::Interactions::Config::get selfMode]

    if {$selfMode || $selTextB eq ""} {
        set selTextB $selTextA
        set twoSelections 0
    } else {
        set twoSelections 1
    }

    set options [::Interactions::Config::get_analysis_options]

    if {$debug} {
        puts "Analyzing frame $frame: '$selTextA' vs '$selTextB'"
    }

    # Create selections for this frame
    set selA [atomselect $molid $selTextA frame $frame]
    if {$twoSelections} {
        set selB [atomselect $molid $selTextB frame $frame]
    } else {
        set selB $selA
    }

    set results [dict create \
        hbonds {} \
        saltbridges {} \
        contacts {} \
        all_interactions {}]

    # Build static atom cache for this analysis
    build_static_atom_cache $molid $selA $selB $twoSelections

    try {
        # Detect H-bonds
        if {[dict get $options compute_hbonds]} {
            set hbonds [detect_hbonds $molid $selA $selB \
                [dict get $options hbond_dist_cutoff] \
                [dict get $options hbond_angle_cutoff] \
                $twoSelections]
            dict set results hbonds $hbonds
        }

        # Detect salt bridges
        if {[dict get $options compute_salt]} {
            set saltbridges [detect_salt_bridges $molid $selA $selB \
                [dict get $options salt_dist_cutoff] $twoSelections]
            dict set results saltbridges $saltbridges
        }

        # Detect general contacts
        if {[dict get $options compute_contacts]} {
            set contacts [detect_contacts $molid $selA $selB \
                [dict get $options contact_dist_cutoff] $twoSelections]
            dict set results contacts $contacts
        }

        # Combine all interactions with type tags
        set all {}
        foreach hb [dict get $results hbonds] {
            dict set hb type "hbond"
            lappend all $hb
        }
        foreach sb [dict get $results saltbridges] {
            dict set sb type "salt"
            lappend all $sb
        }
        foreach ct [dict get $results contacts] {
            dict set ct type "contact"
            lappend all $ct
        }
        dict set results all_interactions $all

    } finally {
        $selA delete
        if {$twoSelections} {
            $selB delete
        }
        clear_atom_cache
    }

    return $results
}

proc ::Interactions::Analysis::analyze_trajectory {molid progress_callback} {
    # Analyze interactions across trajectory with persistence tracking
    # Pattern follows VMD's hbonds plugin approach

    variable debug

    # Initialize timing
    init_timing
    ::Interactions::Timing::start TOTAL_TRAJECTORY

    set selTextA [::Interactions::Config::get_active_selection_a]
    set selTextB [::Interactions::Config::get_active_selection_b]
    set selfMode [::Interactions::Config::get selfMode]

    if {$selfMode || $selTextB eq ""} {
        set selTextB $selTextA
        set twoSelections 0
    } else {
        set twoSelections 1
    }

    set options [::Interactions::Config::get_analysis_options]
    lassign [::Interactions::Config::get_frame_range $molid] frameStart frameEnd

    set numFrames [expr {$frameEnd - $frameStart + 1}]

    if {$debug} {
        puts "Analyzing trajectory: frames $frameStart to $frameEnd ($numFrames frames)"
    }

    # Create persistent selections (updated each frame like VMD's hbonds plugin)
    set selA [atomselect $molid $selTextA]
    if {$twoSelections} {
        set selB [atomselect $molid $selTextB]
    } else {
        set selB $selA
    }

    # Get unique residues for heatmap (only need to do this once)
    set residues_a [get_unique_residues $molid $selTextA]
    set residues_b [get_unique_residues $molid $selTextB]

    # KEY OPTIMIZATION: Build static atom property cache ONCE before frame loop
    # resid, chain, resname, name don't change across frames - only coordinates do
    build_static_atom_cache $molid $selA $selB $twoSelections

    # Accumulators: key -> count
    set hbond_counts [dict create]
    set hbond_data [dict create]
    set salt_counts [dict create]
    set salt_data [dict create]
    set contact_counts [dict create]
    set contact_data [dict create]

    # Per-pair frame presence tracking (key -> list of 0/1 for each frame)
    # Using compact boolean lists instead of frame indices for memory efficiency
    set hbond_presence [dict create]
    set salt_presence [dict create]
    set contact_presence [dict create]

    # Timeline data (per-frame counts)
    set timeline_hbonds {}
    set timeline_salt {}
    set timeline_contacts {}

    # Per-frame pair lists (for drill-down from aggregate timeline)
    # frame_index -> list of pair keys present in that frame
    set frame_pairs_hbonds [dict create]
    set frame_pairs_salt [dict create]
    set frame_pairs_contacts [dict create]

    try {
        for {set frame $frameStart} {$frame <= $frameEnd} {incr frame} {
            # Update progress
            if {$progress_callback ne ""} {
                set current [expr {$frame - $frameStart + 1}]
                {*}$progress_callback $current $numFrames
            }

            # Update selections to current frame
            ::Interactions::Timing::start SELECTION_UPDATE
            $selA frame $frame
            $selA update
            if {$twoSelections} {
                $selB frame $frame
                $selB update
            }
            ::Interactions::Timing::stop SELECTION_UPDATE

            # Detect H-bonds for this frame
            set frame_idx [expr {$frame - $frameStart}]
            if {[dict get $options compute_hbonds]} {
                ::Interactions::Timing::start HBONDS_TOTAL
                set frame_hbonds [detect_hbonds $molid $selA $selB \
                    [dict get $options hbond_dist_cutoff] \
                    [dict get $options hbond_angle_cutoff] \
                    $twoSelections]
                ::Interactions::Timing::stop HBONDS_TOTAL

                lappend timeline_hbonds [llength $frame_hbonds]

                # Accumulate by residue pair (or atom pair in detailed mode)
                # Also track per-pair presence and per-frame pair lists
                ::Interactions::Timing::start ACCUMULATION
                set frame_hbond_keys {}
                foreach hb $frame_hbonds {
                    set key [make_interaction_key $hb "hbond"]
                    dict incr hbond_counts $key
                    if {![dict exists $hbond_data $key]} {
                        dict set hbond_data $key $hb
                        # Initialize presence list with zeros for all previous frames
                        dict set hbond_presence $key [lrepeat $frame_idx 0]
                    }
                    # Mark this pair as present in current frame
                    dict lappend hbond_presence $key 1
                    lappend frame_hbond_keys $key
                }
                # Mark absent pairs with 0 for this frame (use dict for O(1) lookup)
                set frame_key_set [dict create]
                foreach k $frame_hbond_keys { dict set frame_key_set $k 1 }
                dict for {key presence_list} $hbond_presence {
                    if {![dict exists $frame_key_set $key]} {
                        dict lappend hbond_presence $key 0
                    }
                }
                # Store which pairs are present in this frame (for drill-down)
                dict set frame_pairs_hbonds $frame_idx $frame_hbond_keys
                ::Interactions::Timing::stop ACCUMULATION
            } else {
                lappend timeline_hbonds 0
                dict set frame_pairs_hbonds $frame_idx {}
            }

            # Detect salt bridges for this frame
            if {[dict get $options compute_salt]} {
                ::Interactions::Timing::start SALT_TOTAL
                set frame_salt [detect_salt_bridges $molid $selA $selB \
                    [dict get $options salt_dist_cutoff] $twoSelections]
                ::Interactions::Timing::stop SALT_TOTAL

                lappend timeline_salt [llength $frame_salt]

                ::Interactions::Timing::start ACCUMULATION
                set frame_salt_keys {}
                foreach sb $frame_salt {
                    set key [make_interaction_key $sb]
                    dict incr salt_counts $key
                    if {![dict exists $salt_data $key]} {
                        dict set salt_data $key $sb
                        dict set salt_presence $key [lrepeat $frame_idx 0]
                    }
                    dict lappend salt_presence $key 1
                    lappend frame_salt_keys $key
                }
                set frame_key_set [dict create]
                foreach k $frame_salt_keys { dict set frame_key_set $k 1 }
                dict for {key presence_list} $salt_presence {
                    if {![dict exists $frame_key_set $key]} {
                        dict lappend salt_presence $key 0
                    }
                }
                dict set frame_pairs_salt $frame_idx $frame_salt_keys
                ::Interactions::Timing::stop ACCUMULATION
            } else {
                lappend timeline_salt 0
                dict set frame_pairs_salt $frame_idx {}
            }

            # Detect contacts for this frame
            if {[dict get $options compute_contacts]} {
                ::Interactions::Timing::start CONTACTS_TOTAL
                set frame_contacts [detect_contacts $molid $selA $selB \
                    [dict get $options contact_dist_cutoff] $twoSelections]
                ::Interactions::Timing::stop CONTACTS_TOTAL

                lappend timeline_contacts [llength $frame_contacts]

                ::Interactions::Timing::start ACCUMULATION
                set frame_contact_keys {}
                foreach ct $frame_contacts {
                    set key [make_interaction_key $ct]
                    dict incr contact_counts $key
                    if {![dict exists $contact_data $key]} {
                        dict set contact_data $key $ct
                        dict set contact_presence $key [lrepeat $frame_idx 0]
                    }
                    dict lappend contact_presence $key 1
                    lappend frame_contact_keys $key
                }
                set frame_key_set [dict create]
                foreach k $frame_contact_keys { dict set frame_key_set $k 1 }
                dict for {key presence_list} $contact_presence {
                    if {![dict exists $frame_key_set $key]} {
                        dict lappend contact_presence $key 0
                    }
                }
                dict set frame_pairs_contacts $frame_idx $frame_contact_keys
                ::Interactions::Timing::stop ACCUMULATION
            } else {
                lappend timeline_contacts 0
                dict set frame_pairs_contacts $frame_idx {}
            }
        }
    } finally {
        $selA delete
        if {$twoSelections} {
            $selB delete
        }
        # Clear atom cache to free memory
        clear_atom_cache
    }

    # Convert to final lists with persistence (occupancy) and presence vectors
    set hbonds [finalize_interactions $hbond_counts $hbond_data $hbond_presence $numFrames "hbond"]
    set saltbridges [finalize_interactions $salt_counts $salt_data $salt_presence $numFrames "salt"]
    set contacts [finalize_interactions $contact_counts $contact_data $contact_presence $numFrames "contact"]

    # Combine and sort by persistence
    set all_interactions [concat $hbonds $saltbridges $contacts]
    set all_interactions [lsort -command compare_by_persistence $all_interactions]

    # Build heatmap matrix
    set heatmap_data [::Interactions::Data::build_heatmap_matrix \
        $all_interactions $residues_a $residues_b]

    # Stop total timer and report
    ::Interactions::Timing::stop TOTAL_TRAJECTORY
    finish_timing

    return [dict create \
        interactions $all_interactions \
        hbonds $hbonds \
        saltbridges $saltbridges \
        contacts $contacts \
        timeline_hbonds $timeline_hbonds \
        timeline_salt $timeline_salt \
        timeline_contacts $timeline_contacts \
        frame_pairs_hbonds $frame_pairs_hbonds \
        frame_pairs_salt $frame_pairs_salt \
        frame_pairs_contacts $frame_pairs_contacts \
        heatmap_data $heatmap_data \
        residues_a $residues_a \
        residues_b $residues_b \
        resinfo_a [format_resinfo $residues_a] \
        resinfo_b [format_resinfo $residues_b] \
        frame_start $frameStart \
        frame_end $frameEnd \
        statistics [dict create \
            frames_analyzed $numFrames \
            total_hbonds [llength $hbonds] \
            total_salt [llength $saltbridges] \
            total_contacts [llength $contacts]]]
}

################################################################################
# H-bond Detection (follows VMD hbonds plugin pattern)
################################################################################

proc ::Interactions::Analysis::detect_hbonds {molid selA selB dist_cutoff angle_cutoff twoSelections} {
    # Detect hydrogen bonds using VMD's measure hbonds
    # Returns list of interaction dicts with residue pair info

    set hbonds_list {}

    # Call measure hbonds (the heavy lifting is done in C)
    ::Interactions::Timing::start MEASURE_HBONDS
    if {$twoSelections} {
        # With two selections, check both directions like VMD's hbonds plugin
        set hbonds1 [measure hbonds $dist_cutoff $angle_cutoff $selA $selB]
        set hbonds2 [measure hbonds $dist_cutoff $angle_cutoff $selB $selA]
    } else {
        # Single selection - self mode
        set hbonds1 [measure hbonds $dist_cutoff $angle_cutoff $selA]
        set hbonds2 {}
    }
    ::Interactions::Timing::stop MEASURE_HBONDS

    # Process results using the static cache + coordinate fetch
    # Use shared seen_pairs dict to deduplicate across both directions (A->B and B->A)
    ::Interactions::Timing::start HBONDS_POSTPROCESS
    set seen_pairs [dict create]
    set hbonds_list [process_hbonds_with_cache $molid $hbonds1 $hbonds_list seen_pairs]
    if {$twoSelections && [llength [lindex $hbonds2 0]] > 0} {
        set hbonds_list [process_hbonds_with_cache $molid $hbonds2 $hbonds_list seen_pairs]
    }
    ::Interactions::Timing::stop HBONDS_POSTPROCESS

    return $hbonds_list
}

proc ::Interactions::Analysis::process_hbonds_with_cache {molid hbonds_result hbonds_list seen_pairs_var} {
    # Process output from measure hbonds into our interaction format
    # OPTIMIZED: Uses static cache for residue info, fetches coords only for hbond atoms
    # seen_pairs_var: name of caller's dict for cross-direction deduplication

    upvar 1 $seen_pairs_var seen_pairs
    variable static_atom_cache

    lassign $hbonds_result donor_indices acceptor_indices hydrogen_indices

    set n_hbonds [llength $donor_indices]
    if {$n_hbonds == 0} {
        return $hbonds_list
    }

    # Check if detailed mode is enabled (includes donor/acceptor atom names)
    set detailed_mode [::Interactions::Config::get hbondDetailedMode]

    for {set i 0} {$i < $n_hbonds} {incr i} {
        set d_idx [lindex $donor_indices $i]
        set a_idx [lindex $acceptor_indices $i]

        # Get STATIC atom info from pre-built cache (O(1) array access)
        if {![info exists static_atom_cache($d_idx)] || ![info exists static_atom_cache($a_idx)]} {
            continue
        }
        lassign $static_atom_cache($d_idx) d_resid d_chain d_resname d_name d_segname
        lassign $static_atom_cache($a_idx) a_resid a_chain a_resname a_name a_segname

        # Create pair key for deduplication
        if {$detailed_mode} {
            # In detailed mode, include atom names to track each unique H-bond
            set pairKey [make_hbond_detailed_key $d_chain $d_resid $d_name $a_chain $a_resid $a_name]
        } else {
            # Standard mode: deduplicate by residue pair only
            set pairKey [make_residue_pair_key $d_chain $d_resid $a_chain $a_resid]
        }

        # Skip if we've seen this pair in this frame
        if {[dict exists $seen_pairs $pairKey]} {
            continue
        }
        dict set seen_pairs $pairKey 1

        # Build interaction record (always include atom names for display)
        set interaction [dict create \
            residA $d_resid \
            chainA $d_chain \
            resnameA $d_resname \
            atomA $d_name \
            segnameA $d_segname \
            residB $a_resid \
            chainB $a_chain \
            resnameB $a_resname \
            atomB $a_name \
            segnameB $a_segname]

        lappend hbonds_list $interaction
    }

    return $hbonds_list
}

proc ::Interactions::Analysis::make_hbond_detailed_key {chainA residA atomA chainB residB atomB} {
    # Create a canonical key that includes atom names for detailed H-bond tracking
    # Ensures consistent ordering regardless of which selection the atoms came from

    set keyA "${chainA}:${residA}:${atomA}"
    set keyB "${chainB}:${residB}:${atomB}"

    if {$keyA < $keyB} {
        return "${keyA}|${keyB}"
    } else {
        return "${keyB}|${keyA}"
    }
}

################################################################################
# Salt Bridge Detection
################################################################################

proc ::Interactions::Analysis::detect_salt_bridges {molid selA selB cutoff twoSelections} {
    # Detect salt bridges between charged residue pairs
    # Uses measure contacts for efficiency

    set saltbridges_list {}

    # Define charged atom selections
    # Acidic: ASP (OD1, OD2), GLU (OE1, OE2)
    # Basic: LYS (NZ), ARG (NH1, NH2, NE)
    set acidic_text "(resname ASP GLU) and (name OD1 OD2 OE1 OE2)"
    set basic_text "(resname LYS ARG HIS) and (name NZ NH1 NH2 NE ND1 NE2)"

    # Get the current frame from the parent selection so sub-selections match
    set current_frame [$selA frame]

    # Create selections for charged atoms within the user selections
    set acidicA [atomselect $molid "([$selA text]) and $acidic_text" frame $current_frame]
    set basicA [atomselect $molid "([$selA text]) and $basic_text" frame $current_frame]

    if {$twoSelections} {
        set acidicB [atomselect $molid "([$selB text]) and $acidic_text" frame $current_frame]
        set basicB [atomselect $molid "([$selB text]) and $basic_text" frame $current_frame]
    } else {
        set acidicB $acidicA
        set basicB $basicA
    }

    try {
        # Check acidic A vs basic B
        if {[$acidicA num] > 0 && [$basicB num] > 0} {
            set saltbridges_list [find_salt_bridge_contacts_fast $molid $acidicA $basicB $cutoff $saltbridges_list]
        }

        # Check basic A vs acidic B (only if two selections to avoid duplicates)
        if {$twoSelections && [$basicA num] > 0 && [$acidicB num] > 0} {
            set saltbridges_list [find_salt_bridge_contacts_fast $molid $basicA $acidicB $cutoff $saltbridges_list]
        }

    } finally {
        $acidicA delete
        $basicA delete
        if {$twoSelections} {
            $acidicB delete
            $basicB delete
        }
    }

    return $saltbridges_list
}

proc ::Interactions::Analysis::find_salt_bridge_contacts_fast {molid sel1 sel2 cutoff result_list} {
    # Find salt bridge contacts and return unique residue pairs
    # OPTIMIZED: Uses static cache for residue info

    variable static_atom_cache

    ::Interactions::Timing::start MEASURE_SALT_CONTACTS
    set contacts [measure contacts $cutoff $sel1 $sel2]
    ::Interactions::Timing::stop MEASURE_SALT_CONTACTS

    lassign $contacts indices1 indices2

    if {[llength $indices1] == 0} {
        return $result_list
    }

    ::Interactions::Timing::start SALT_POSTPROCESS

    set seen_pairs [dict create]

    set n [llength $indices1]
    for {set i 0} {$i < $n} {incr i} {
        set idx1 [lindex $indices1 $i]
        set idx2 [lindex $indices2 $i]

        # Get STATIC atom info from pre-built cache (O(1) array access)
        if {![info exists static_atom_cache($idx1)] || ![info exists static_atom_cache($idx2)]} {
            continue
        }
        lassign $static_atom_cache($idx1) r1_resid r1_chain r1_resname r1_name r1_segname
        lassign $static_atom_cache($idx2) r2_resid r2_chain r2_resname r2_name r2_segname

        # Skip same residue
        if {$r1_resid == $r2_resid && $r1_chain eq $r2_chain} {
            continue
        }

        # Create pair key
        set pairKey [make_residue_pair_key $r1_chain $r1_resid $r2_chain $r2_resid]

        if {[dict exists $seen_pairs $pairKey]} {
            continue
        }
        dict set seen_pairs $pairKey 1

        lappend result_list [dict create \
            residA $r1_resid \
            chainA $r1_chain \
            resnameA $r1_resname \
            segnameA $r1_segname \
            residB $r2_resid \
            chainB $r2_chain \
            resnameB $r2_resname \
            segnameB $r2_segname]
    }

    ::Interactions::Timing::stop SALT_POSTPROCESS

    return $result_list
}

################################################################################
# General Contact Detection
################################################################################

proc ::Interactions::Analysis::detect_contacts {molid selA selB cutoff twoSelections} {
    # Detect general contacts using measure contacts
    # Groups by residue pair
    # OPTIMIZED: No distance calculation needed - measure contacts already applies cutoff
    #            Uses static cache for residue info (O(1) array lookup, no atomselect per frame)

    variable static_atom_cache

    set contacts_list {}

    # Use measure contacts directly on full selections
    ::Interactions::Timing::start MEASURE_CONTACTS
    set contacts [measure contacts $cutoff $selA $selB]
    ::Interactions::Timing::stop MEASURE_CONTACTS

    lassign $contacts indicesA indicesB

    if {[llength $indicesA] == 0} {
        return $contacts_list
    }

    ::Interactions::Timing::start CONTACTS_POSTPROCESS

    # Group by residue pair - NO atomselect needed, just static cache lookups
    set pair_info [dict create]

    set n [llength $indicesA]
    for {set i 0} {$i < $n} {incr i} {
        set idxA [lindex $indicesA $i]
        set idxB [lindex $indicesB $i]

        # Get STATIC atom info from pre-built cache (O(1) array access)
        if {![info exists static_atom_cache($idxA)] || ![info exists static_atom_cache($idxB)]} {
            continue
        }
        lassign $static_atom_cache($idxA) rA_resid rA_chain rA_resname rA_name rA_segname
        lassign $static_atom_cache($idxB) rB_resid rB_chain rB_resname rB_name rB_segname

        # Skip same residue
        if {$rA_resid == $rB_resid && $rA_chain eq $rB_chain} {
            continue
        }

        # Skip adjacent residues in same chain (trivial backbone contacts)
        if {$rA_chain eq $rB_chain} {
            set diff [expr {abs($rA_resid - $rB_resid)}]
            if {$diff <= 1} {
                continue
            }
        }

        # Create pair key
        set pairKey [make_residue_pair_key $rA_chain $rA_resid $rB_chain $rB_resid]

        # Track unique pairs (first occurrence stores the info)
        if {![dict exists $pair_info $pairKey]} {
            dict set pair_info $pairKey [dict create \
                residA $rA_resid chainA $rA_chain resnameA $rA_resname segnameA $rA_segname \
                residB $rB_resid chainB $rB_chain resnameB $rB_resname segnameB $rB_segname]
        }
    }

    # Build final list
    dict for {pairKey info} $pair_info {
        set contact_type [::Interactions::Validation::classify_contact \
            [dict get $info resnameA] [dict get $info resnameB]]
        dict set info contact_type $contact_type
        lappend contacts_list $info
    }

    ::Interactions::Timing::stop CONTACTS_POSTPROCESS

    return $contacts_list
}

################################################################################
# Helper Functions
################################################################################

proc ::Interactions::Analysis::make_residue_pair_key {chain1 resid1 chain2 resid2} {
    # Create canonical key for residue pair (smaller first)
    if {$chain1 > $chain2 || ($chain1 eq $chain2 && $resid1 > $resid2)} {
        return "${chain2}:${resid2}-${chain1}:${resid1}"
    }
    return "${chain1}:${resid1}-${chain2}:${resid2}"
}

proc ::Interactions::Analysis::make_interaction_key {interaction {type ""}} {
    set residA [dict get $interaction residA]
    set chainA [dict get $interaction chainA]
    set residB [dict get $interaction residB]
    set chainB [dict get $interaction chainB]

    # For H-bonds in detailed mode, include atom names in the key
    if {$type eq "hbond" && [::Interactions::Config::get hbondDetailedMode]} {
        if {[dict exists $interaction atomA] && [dict exists $interaction atomB]} {
            set atomA [dict get $interaction atomA]
            set atomB [dict get $interaction atomB]
            return [make_hbond_detailed_key $chainA $residA $atomA $chainB $residB $atomB]
        }
    }

    return [make_residue_pair_key $chainA $residA $chainB $residB]
}

proc ::Interactions::Analysis::get_unique_residues {molid seltext} {
    # Returns list of unique residues as dicts

    set sel [atomselect $molid $seltext]
    set residata [$sel get {resid chain resname}]
    $sel delete

    set seen [dict create]
    set residues {}

    foreach res $residata {
        lassign $res resid chain resname
        set key "${chain}:${resid}"
        if {![dict exists $seen $key]} {
            dict set seen $key 1
            lappend residues [dict create resid $resid chain $chain resname $resname]
        }
    }

    # Sort by chain then resid
    return [lsort -command compare_residues $residues]
}

proc ::Interactions::Analysis::compare_residues {a b} {
    set chainA [dict get $a chain]
    set chainB [dict get $b chain]
    set comp [string compare $chainA $chainB]
    if {$comp != 0} {
        return $comp
    }
    return [expr {[dict get $a resid] - [dict get $b resid]}]
}

proc ::Interactions::Analysis::finalize_interactions {counts_dict data_dict presence_dict numFrames type} {
    # Convert count/data/presence dicts to list with persistence (occupancy)
    # Each interaction now includes a presence_vector (list of 0/1 for each frame)

    if {$numFrames <= 0} {
        return {}
    }

    set result {}

    dict for {key count} $counts_dict {
        set data [dict get $data_dict $key]
        set persistence [expr {100.0 * $count / $numFrames}]

        dict set data persistence [format "%.1f" $persistence]
        dict set data frames_present $count
        dict set data type $type
        dict set data key $key

        # Add presence vector (compact boolean list)
        if {[dict exists $presence_dict $key]} {
            set presence_vector [dict get $presence_dict $key]
            dict set data presence_vector $presence_vector

            # Calculate temporal statistics
            set stats [calculate_temporal_stats $presence_vector]
            dict set data first_frame [dict get $stats first_frame]
            dict set data last_frame [dict get $stats last_frame]
            dict set data longest_stretch [dict get $stats longest_stretch]
            dict set data num_segments [dict get $stats num_segments]
        }

        lappend result $data
    }

    return $result
}

proc ::Interactions::Analysis::calculate_temporal_stats {presence_vector} {
    # Calculate temporal statistics from a presence vector (list of 0/1)
    # Returns dict with: first_frame, last_frame, longest_stretch, num_segments

    set first_frame -1
    set last_frame -1
    set longest_stretch 0
    set current_stretch 0
    set num_segments 0
    set in_segment 0

    set n [llength $presence_vector]
    for {set i 0} {$i < $n} {incr i} {
        set present [lindex $presence_vector $i]
        if {$present} {
            if {$first_frame < 0} {
                set first_frame $i
            }
            set last_frame $i
            incr current_stretch
            if {!$in_segment} {
                incr num_segments
                set in_segment 1
            }
        } else {
            if {$current_stretch > $longest_stretch} {
                set longest_stretch $current_stretch
            }
            set current_stretch 0
            set in_segment 0
        }
    }

    # Check final stretch
    if {$current_stretch > $longest_stretch} {
        set longest_stretch $current_stretch
    }

    return [dict create \
        first_frame $first_frame \
        last_frame $last_frame \
        longest_stretch $longest_stretch \
        num_segments $num_segments]
}

proc ::Interactions::Analysis::compare_by_persistence {a b} {
    set pa [dict get $a persistence]
    set pb [dict get $b persistence]
    if {$pa > $pb} { return -1 }
    if {$pa < $pb} { return 1 }
    return 0
}

proc ::Interactions::Analysis::format_resinfo {residues} {
    set labels {}
    foreach res $residues {
        lappend labels "[dict get $res resname][dict get $res resid]:[dict get $res chain]"
    }
    return $labels
}

puts "Interactions::Analysis module loaded"
