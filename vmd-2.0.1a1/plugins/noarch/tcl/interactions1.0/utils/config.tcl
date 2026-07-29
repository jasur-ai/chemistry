################################################################################
# Configuration Management Module
# Handles all plugin settings with defaults and persistence
################################################################################

namespace eval ::Interactions::Config {

    # Default configuration values
    variable defaults
    array set defaults {
        selectionA          "protein"
        selectionB          ""
        selfMode            0
        hbondDist           3.5
        hbondAngle          120
        saltDist            4.0
        contactDist         4.5
        analysisMode        "current"
        frameStart          0
        frameEnd            -1
        frameStep           1
        showHbonds          1
        showSalt            1
        showContacts        1
        colorScheme         "rainbow"
        uiScale             "small"
        tablePageSize       100
        persistenceThreshold 10.0
        selectionModifierA  "none"
        selectionModifierB  "none"
        showTiming          0
        persistenceMin      0.0
        persistenceMax      100.0
        heatmapShowHbonds   1
        heatmapShowSalt     1
        heatmapShowContacts 1
        heatmapHideEmpty    0
        hbondDetailedMode   0
    }

    # Current settings (initialized from defaults)
    variable settings
    array set settings [array get defaults]

    # Configuration fingerprints for change detection
    variable config_fingerprints
    array set config_fingerprints {}

    # Last calculated config for each analysis type
    variable last_calculated_config
    array set last_calculated_config {}
}

################################################################################
# Basic Accessors
################################################################################

proc ::Interactions::Config::get {key} {
    variable settings
    if {[info exists settings($key)]} {
        return $settings($key)
    }
    return ""
}

proc ::Interactions::Config::setval {key value} {
    variable settings
    set settings($key) $value
}

proc ::Interactions::Config::exists {key} {
    variable settings
    return [info exists settings($key)]
}

################################################################################
# Bulk Operations
################################################################################

proc ::Interactions::Config::get_all {} {
    variable settings
    return [array get settings]
}

proc ::Interactions::Config::set_all {config_list} {
    variable settings
    array set settings $config_list
}

proc ::Interactions::Config::reset_defaults {} {
    variable settings
    variable defaults
    array set settings [array get defaults]
}

################################################################################
# Active Selection Building
################################################################################

# Get the effective selection text for Selection A with modifiers applied
proc ::Interactions::Config::get_active_selection_a {} {
    variable settings

    set base $settings(selectionA)
    set modifier $settings(selectionModifierA)

    if {$base eq ""} {
        return ""
    }

    return [apply_modifier $base $modifier]
}

# Get the effective selection text for Selection B with modifiers applied
proc ::Interactions::Config::get_active_selection_b {} {
    variable settings

    # In self mode, return selection A
    if {$settings(selfMode)} {
        return [get_active_selection_a]
    }

    set base $settings(selectionB)
    set modifier $settings(selectionModifierB)

    if {$base eq ""} {
        return ""
    }

    return [apply_modifier $base $modifier]
}

# Apply a modifier to a base selection
proc ::Interactions::Config::apply_modifier {base modifier} {
    switch $modifier {
        "backbone" {
            return "($base) and backbone"
        }
        "sidechain" {
            return "($base) and sidechain"
        }
        "heavy" {
            return "($base) and noh"
        }
        "ca" {
            return "($base) and name CA"
        }
        default {
            return $base
        }
    }
}

################################################################################
# Frame Range Helpers
################################################################################

proc ::Interactions::Config::get_frame_range {molid} {
    variable settings

    set num_frames [molinfo $molid get numframes]
    if {$num_frames == 0} {
        return {0 0}
    }

    switch $settings(analysisMode) {
        "current" {
            set frame [molinfo $molid get frame]
            return [list $frame $frame]
        }
        "all" {
            return [list 0 [expr {$num_frames - 1}]]
        }
        "range" {
            set start $settings(frameStart)
            set end $settings(frameEnd)

            # Handle -1 as "last frame"
            if {$end < 0} {
                set end [expr {$num_frames - 1}]
            }

            # Clamp to valid range
            set start [expr {max(0, min($start, $num_frames - 1))}]
            set end [expr {max($start, min($end, $num_frames - 1))}]

            return [list $start $end]
        }
        default {
            return [list 0 [expr {$num_frames - 1}]]
        }
    }
}

################################################################################
# Configuration Fingerprinting (for caching/change detection)
################################################################################

proc ::Interactions::Config::get_config_fingerprint {{analysis_type "interactions"}} {
    variable settings

    set fp ""
    append fp "selA:$settings(selectionA),"
    append fp "selB:$settings(selectionB),"
    append fp "self:$settings(selfMode),"
    append fp "modA:$settings(selectionModifierA),"
    append fp "modB:$settings(selectionModifierB),"
    append fp "hbDist:$settings(hbondDist),"
    append fp "hbAngle:$settings(hbondAngle),"
    append fp "saltDist:$settings(saltDist),"
    append fp "contDist:$settings(contactDist),"
    append fp "mode:$settings(analysisMode),"
    append fp "start:$settings(frameStart),"
    append fp "end:$settings(frameEnd),"
    append fp "hbDetail:$settings(hbondDetailedMode),"

    # Add molecule info if available
    if {[info commands molinfo] ne ""} {
        set molid [::Interactions::Input::get_selected_molid]
        if {$molid >= 0} {
            append fp "mol:$molid,"
            append fp "frames:[molinfo $molid get numframes],"
        }
    }

    return $fp
}

proc ::Interactions::Config::mark_config_calculated {analysis_type} {
    variable last_calculated_config
    set last_calculated_config($analysis_type) [get_config_fingerprint $analysis_type]
}

proc ::Interactions::Config::clear_config_cache {analysis_type} {
    variable last_calculated_config
    if {[info exists last_calculated_config($analysis_type)]} {
        unset last_calculated_config($analysis_type)
    }
}

proc ::Interactions::Config::check_config_changed {analysis_type} {
    variable last_calculated_config

    set current_fp [get_config_fingerprint $analysis_type]

    if {![info exists last_calculated_config($analysis_type)]} {
        return [list 1 $current_fp]
    }

    set last_fp $last_calculated_config($analysis_type)
    set changed [expr {$current_fp ne $last_fp}]

    return [list $changed $current_fp]
}

################################################################################
# Cutoff Accessors
################################################################################

proc ::Interactions::Config::get_hbond_cutoffs {} {
    variable settings
    return [list $settings(hbondDist) $settings(hbondAngle)]
}

proc ::Interactions::Config::get_salt_cutoff {} {
    variable settings
    return $settings(saltDist)
}

proc ::Interactions::Config::get_contact_cutoff {} {
    variable settings
    return $settings(contactDist)
}

################################################################################
# Analysis Options Builder
################################################################################

proc ::Interactions::Config::get_analysis_options {} {
    variable settings

    return [list \
        compute_hbonds $settings(showHbonds) \
        compute_salt $settings(showSalt) \
        compute_contacts $settings(showContacts) \
        hbond_dist_cutoff $settings(hbondDist) \
        hbond_angle_cutoff $settings(hbondAngle) \
        salt_dist_cutoff $settings(saltDist) \
        contact_dist_cutoff $settings(contactDist) \
        persistence_threshold $settings(persistenceThreshold) \
    ]
}

puts "Interactions::Config module loaded"
