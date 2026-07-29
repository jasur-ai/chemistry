################################################################################
# Data Manager Module
# Handles data storage, caching, and observer notifications
################################################################################

namespace eval ::Interactions::Data {

    # Main storage for current display data
    variable storage
    array set storage {
        interactions        {}
        hbonds              {}
        saltbridges         {}
        contacts            {}
        timeline_hbonds     {}
        timeline_salt       {}
        timeline_contacts   {}
        frame_pairs_hbonds  {}
        frame_pairs_salt    {}
        frame_pairs_contacts {}
        heatmap_data        {}
        residues_a          {}
        residues_b          {}
        resinfo_a           {}
        resinfo_b           {}
        frame_start         0
        frame_end           0
        statistics          {}
    }

    # Per-molecule cache for multi-molecule analysis
    variable mol_cache
    array set mol_cache {}

    # Current molecule being displayed
    variable current_molid -1

    # Observer callbacks
    variable observers {}
}

################################################################################
# Basic Storage Operations
################################################################################

proc ::Interactions::Data::store {type data} {
    variable storage

    if {![info exists storage($type)]} {
        puts "Interactions::Data: Warning - unknown storage type '$type'"
    }

    set storage($type) $data
    notify_observers $type $data
}

proc ::Interactions::Data::retrieve {type} {
    variable storage

    if {[info exists storage($type)]} {
        return $storage($type)
    }
    return {}
}

proc ::Interactions::Data::exists {type} {
    variable storage

    if {![info exists storage($type)]} {
        return 0
    }

    set data $storage($type)
    if {$data eq ""} {
        return 0
    }
    if {[llength $data] == 0} {
        return 0
    }

    return 1
}

proc ::Interactions::Data::clear {type} {
    variable storage
    variable mol_cache
    variable current_molid

    if {$type eq "all"} {
        foreach key [array names storage] {
            set storage($key) {}
        }
        array unset mol_cache
        array set mol_cache {}
        set current_molid -1
        notify_observers "all" {}
    } elseif {[info exists storage($type)]} {
        set storage($type) {}
        notify_observers $type {}
    }
}

################################################################################
# Observer Pattern
################################################################################

proc ::Interactions::Data::add_observer {callback} {
    variable observers
    if {[lsearch -exact $observers $callback] < 0} {
        lappend observers $callback
    }
}

proc ::Interactions::Data::remove_observer {callback} {
    variable observers
    set idx [lsearch -exact $observers $callback]
    if {$idx >= 0} {
        set observers [lreplace $observers $idx $idx]
    }
}

proc ::Interactions::Data::notify_observers {type data} {
    variable observers
    foreach callback $observers {
        if {[catch {$callback $type $data} err]} {
            puts "Interactions::Data: Observer error: $err"
        }
    }
}

################################################################################
# Statistics Calculation
################################################################################

proc ::Interactions::Data::get_statistics {} {
    variable storage

    set stats [dict create \
        total_interactions 0 \
        hbonds 0 \
        saltbridges 0 \
        contacts 0 \
        avg_persistence 0.0 \
        frames_analyzed 0]

    set interactions $storage(interactions)
    if {[llength $interactions] == 0} {
        return $stats
    }

    set total [llength $interactions]
    set hb_count 0
    set salt_count 0
    set contact_count 0
    set total_persistence 0.0

    foreach interaction $interactions {
        set type [dict get $interaction type]
        switch $type {
            "hbond" { incr hb_count }
            "salt"  { incr salt_count }
            "contact" { incr contact_count }
        }

        if {[dict exists $interaction persistence]} {
            set total_persistence [expr {$total_persistence + [dict get $interaction persistence]}]
        }
    }

    set avg_pers 0.0
    if {$total > 0} {
        set avg_pers [expr {$total_persistence / $total}]
    }

    dict set stats total_interactions $total
    dict set stats hbonds $hb_count
    dict set stats saltbridges $salt_count
    dict set stats contacts $contact_count
    dict set stats avg_persistence [format "%.1f" $avg_pers]

    return $stats
}

proc ::Interactions::Data::get_counts {} {
    variable storage

    set hb_count [llength $storage(hbonds)]
    set salt_count [llength $storage(saltbridges)]
    set contact_count [llength $storage(contacts)]

    return [list $hb_count $salt_count $contact_count]
}

################################################################################
# Per-Molecule Caching
################################################################################

proc ::Interactions::Data::cache_results {molid data} {
    variable mol_cache

    set mol_cache($molid) [dict create \
        interactions [dict get $data interactions] \
        hbonds [dict get $data hbonds] \
        saltbridges [dict get $data saltbridges] \
        contacts [dict get $data contacts] \
        timeline_hbonds [dict get $data timeline_hbonds] \
        timeline_salt [dict get $data timeline_salt] \
        timeline_contacts [dict get $data timeline_contacts] \
        frame_pairs_hbonds [dict get $data frame_pairs_hbonds] \
        frame_pairs_salt [dict get $data frame_pairs_salt] \
        frame_pairs_contacts [dict get $data frame_pairs_contacts] \
        heatmap_data [dict get $data heatmap_data] \
        residues_a [dict get $data residues_a] \
        residues_b [dict get $data residues_b] \
        resinfo_a [dict get $data resinfo_a] \
        resinfo_b [dict get $data resinfo_b] \
        frame_start [dict get $data frame_start] \
        frame_end [dict get $data frame_end] \
        statistics [dict get $data statistics] \
        timestamp [clock seconds] \
        config_hash [::Interactions::Config::get_config_fingerprint]]
}

proc ::Interactions::Data::load_from_cache {molid} {
    variable mol_cache
    variable storage
    variable current_molid

    if {![info exists mol_cache($molid)]} {
        return 0
    }

    set cached $mol_cache($molid)

    # Validate config_hash against current config fingerprint (stale cache check)
    if {[dict exists $cached config_hash]} {
        set cached_hash [dict get $cached config_hash]
        set current_hash [::Interactions::Config::get_config_fingerprint]
        if {$cached_hash ne $current_hash} {
            return 0
        }
    }

    set storage(interactions) [dict get $cached interactions]
    set storage(hbonds) [dict get $cached hbonds]
    set storage(saltbridges) [dict get $cached saltbridges]
    set storage(contacts) [dict get $cached contacts]
    set storage(timeline_hbonds) [dict get $cached timeline_hbonds]
    set storage(timeline_salt) [dict get $cached timeline_salt]
    set storage(timeline_contacts) [dict get $cached timeline_contacts]
    set storage(frame_pairs_hbonds) [dict get $cached frame_pairs_hbonds]
    set storage(frame_pairs_salt) [dict get $cached frame_pairs_salt]
    set storage(frame_pairs_contacts) [dict get $cached frame_pairs_contacts]
    set storage(heatmap_data) [dict get $cached heatmap_data]
    set storage(residues_a) [dict get $cached residues_a]
    set storage(residues_b) [dict get $cached residues_b]
    set storage(resinfo_a) [dict get $cached resinfo_a]
    set storage(resinfo_b) [dict get $cached resinfo_b]
    set storage(frame_start) [dict get $cached frame_start]
    set storage(frame_end) [dict get $cached frame_end]
    set storage(statistics) [dict get $cached statistics]

    set current_molid $molid

    notify_observers "cache_loaded" $molid
    return 1
}

proc ::Interactions::Data::has_cached {molid} {
    variable mol_cache
    return [info exists mol_cache($molid)]
}

proc ::Interactions::Data::get_cached_molecules {} {
    variable mol_cache
    return [lsort -integer [array names mol_cache]]
}

proc ::Interactions::Data::clear_cache {{molid "all"}} {
    variable mol_cache

    if {$molid eq "all"} {
        array unset mol_cache
        array set mol_cache {}
    } elseif {[info exists mol_cache($molid)]} {
        unset mol_cache($molid)
    }
}

proc ::Interactions::Data::get_current_molid {} {
    variable current_molid
    return $current_molid
}

proc ::Interactions::Data::set_current_molid {molid} {
    variable current_molid
    set current_molid $molid
}

################################################################################
# Heatmap Data Helpers
################################################################################

proc ::Interactions::Data::get_filtered_interactions_for_heatmap {} {
    # Returns interactions filtered by heatmap type settings and persistence range
    variable storage

    set all $storage(interactions)
    set filtered {}

    set show_hb [::Interactions::Config::get heatmapShowHbonds]
    set show_salt [::Interactions::Config::get heatmapShowSalt]
    set show_cont [::Interactions::Config::get heatmapShowContacts]

    # Get persistence range filter
    set pers_min [::Interactions::Config::get persistenceMin]
    set pers_max [::Interactions::Config::get persistenceMax]

    foreach interaction $all {
        set type [dict get $interaction type]
        if {$type eq "hbond" && !$show_hb} continue
        if {$type eq "salt" && !$show_salt} continue
        if {$type eq "contact" && !$show_cont} continue

        # Apply persistence range filter
        if {[dict exists $interaction persistence]} {
            set persistence [dict get $interaction persistence]
            if {$persistence < $pers_min || $persistence > $pers_max} continue
        }

        lappend filtered $interaction
    }

    return $filtered
}

proc ::Interactions::Data::build_heatmap_matrix {interactions residues_a residues_b} {
    # Create a residue×residue matrix for heatmap display
    # Rows: residues from selection A
    # Columns: residues from selection B

    set n_rows [llength $residues_a]
    set n_cols [llength $residues_b]

    # Initialize matrix with zeros
    set matrix {}
    for {set i 0} {$i < $n_rows} {incr i} {
        set row {}
        for {set j 0} {$j < $n_cols} {incr j} {
            lappend row 0
        }
        lappend matrix $row
    }

    # Build lookup indices
    set row_lookup [dict create]
    set idx 0
    foreach res $residues_a {
        set key "[dict get $res chain]:[dict get $res resid]"
        dict set row_lookup $key $idx
        incr idx
    }

    set col_lookup [dict create]
    set idx 0
    foreach res $residues_b {
        set key "[dict get $res chain]:[dict get $res resid]"
        dict set col_lookup $key $idx
        incr idx
    }

    # Fill matrix with interaction counts or persistence
    foreach interaction $interactions {
        set keyA "[dict get $interaction chainA]:[dict get $interaction residA]"
        set keyB "[dict get $interaction chainB]:[dict get $interaction residB]"

        set row_idx -1
        set col_idx -1

        if {[dict exists $row_lookup $keyA]} {
            set row_idx [dict get $row_lookup $keyA]
        }
        if {[dict exists $col_lookup $keyB]} {
            set col_idx [dict get $col_lookup $keyB]
        }

        # Also check reverse (for symmetric display)
        if {$row_idx < 0 && [dict exists $row_lookup $keyB]} {
            set row_idx [dict get $row_lookup $keyB]
            if {[dict exists $col_lookup $keyA]} {
                set col_idx [dict get $col_lookup $keyA]
            }
        }

        if {$row_idx >= 0 && $col_idx >= 0} {
            set value 1
            if {[dict exists $interaction persistence]} {
                set value [dict get $interaction persistence]
            }

            set row [lindex $matrix $row_idx]
            set current [lindex $row $col_idx]
            set new_val [expr {$current + $value}]
            lset matrix $row_idx $col_idx $new_val
        }
    }

    return $matrix
}

################################################################################
# Per-Pair Timeline Data Helpers
################################################################################

proc ::Interactions::Data::get_pairs_at_frame {frame_idx} {
    # Returns list of all pair keys present at a specific frame
    # Combines hbonds, salt bridges, and contacts
    variable storage

    set pairs {}

    # Get frame pairs for each type, returning empty list if frame_idx doesn't exist
    set hb_pairs {}
    if {[dict exists $storage(frame_pairs_hbonds) $frame_idx]} {
        set hb_pairs [dict get $storage(frame_pairs_hbonds) $frame_idx]
    }
    set salt_pairs {}
    if {[dict exists $storage(frame_pairs_salt) $frame_idx]} {
        set salt_pairs [dict get $storage(frame_pairs_salt) $frame_idx]
    }
    set contact_pairs {}
    if {[dict exists $storage(frame_pairs_contacts) $frame_idx]} {
        set contact_pairs [dict get $storage(frame_pairs_contacts) $frame_idx]
    }

    # Combine with type information
    foreach key $hb_pairs {
        lappend pairs [list $key "hbond"]
    }
    foreach key $salt_pairs {
        lappend pairs [list $key "salt"]
    }
    foreach key $contact_pairs {
        lappend pairs [list $key "contact"]
    }

    return $pairs
}

proc ::Interactions::Data::get_interaction_by_key {key} {
    # Returns the interaction dict for a given key
    variable storage

    foreach interaction $storage(interactions) {
        if {[dict exists $interaction key] && [dict get $interaction key] eq $key} {
            return $interaction
        }
    }
    return {}
}

proc ::Interactions::Data::get_filtered_interactions_for_pair_timeline {} {
    # Returns interactions filtered by type settings and persistence range
    # for display in the pair timeline tab
    variable storage

    set all $storage(interactions)
    set filtered {}

    set show_hb [::Interactions::Config::get showHbonds]
    set show_salt [::Interactions::Config::get showSalt]
    set show_cont [::Interactions::Config::get showContacts]

    set pers_min [::Interactions::Config::get persistenceMin]
    set pers_max [::Interactions::Config::get persistenceMax]

    foreach interaction $all {
        set type [dict get $interaction type]
        if {$type eq "hbond" && !$show_hb} continue
        if {$type eq "salt" && !$show_salt} continue
        if {$type eq "contact" && !$show_cont} continue

        if {[dict exists $interaction persistence]} {
            set persistence [dict get $interaction persistence]
            if {$persistence < $pers_min || $persistence > $pers_max} continue
        }

        lappend filtered $interaction
    }

    return $filtered
}

proc ::Interactions::Data::get_frame_range {} {
    # Returns the frame range used in the analysis
    variable storage
    return [list $storage(frame_start) $storage(frame_end)]
}

proc ::Interactions::Data::get_num_frames {} {
    # Returns the number of frames analyzed
    variable storage
    set stats $storage(statistics)
    if {[dict exists $stats frames_analyzed]} {
        return [dict get $stats frames_analyzed]
    }
    return 0
}

puts "Interactions::Data module loaded"
