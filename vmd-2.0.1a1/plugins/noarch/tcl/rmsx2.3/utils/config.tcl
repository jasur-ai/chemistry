################################################################################
# Configuration and Constants Module
################################################################################

namespace eval ::RMSDTK::Config {
    # Default settings
    variable defaults {
        windowStep 50
        refFrame 0
        colorScheme "rainbow"
        heatmapMode "image"
        selectionText "protein"
        cellWidth 8
        cellHeight 8
        marginX 30
        marginY 30
        uiScale "small"

        referenceMolecule "self"
        referenceFrameMode "frame"
        alignBeforeCalculation 1
        alignWeight "none"
        trajectoryStart 0
        trajectoryEnd -1
        trajectoryStep 1
        backboneModifier 0
        traceModifier 0
        noHydrogenModifier 0
        activeSelection "protein"
        rmsfPerAtom 0
        useSeparateAlignmentSelection 0
        alignmentSelection "protein"
        alignBackboneModifier 0
        alignTraceModifier 0
        alignNoHydrogenModifier 0
        activeAlignmentSelection "protein"

        colorRangeUseCustom 0
        colorRangeMin 0.0
        colorRangeMax 10.0

        csvDecimalPlaces 3
    }
    
    # Current settings
    variable settings
    array set settings $defaults

    # Config fingerprints for caching (track last calculated config per analysis type)
    variable last_config
    array set last_config {
        rmsd ""
        rmsf ""
        wrmsd ""
        heatmap ""
    }

    proc get {key} {
        variable settings
        if {[info exists settings($key)]} {
            return $settings($key)
        }
        error "Unknown configuration key: $key"
    }

    proc setval {key value} {
        variable settings
        ::set settings($key) $value
    }

    proc reset {} {
        variable settings
        variable defaults
        array set settings $defaults
    }

    # Get current config fingerprint for a specific analysis type
    proc get_config_fingerprint {analysis_type} {
        variable settings

        # Create a string representing current relevant config
        set config_str ""
        append config_str "refmol:$settings(referenceMolecule),"
        append config_str "traj:$settings(trajectoryStart)-$settings(trajectoryEnd)-$settings(trajectoryStep),"
        append config_str "ref:$settings(referenceFrameMode)-$settings(refFrame),"
        append config_str "sel:$settings(activeSelection),"

        # For windowed analyses (wrmsd, heatmap), include window step
        if {$analysis_type eq "wrmsd" || $analysis_type eq "heatmap"} {
            append config_str "win:$settings(windowStep)"
        }

        return $config_str
    }

    # Check if config has changed since last calculation
    proc has_config_changed {analysis_type} {
        variable last_config

        set current_fp [get_config_fingerprint $analysis_type]
        set last_fp $last_config($analysis_type)

        return [expr {$current_fp ne $last_fp}]
    }

    # Optimized: Check if config changed AND return fingerprint in one call
    # Returns list: {changed_boolean current_fingerprint}
    # This avoids computing the fingerprint twice when both values are needed
    proc check_config_changed {analysis_type} {
        variable last_config

        set current_fp [get_config_fingerprint $analysis_type]
        set last_fp $last_config($analysis_type)
        set changed [expr {$current_fp ne $last_fp}]

        return [list $changed $current_fp]
    }

    # Mark config as calculated for this analysis type
    proc mark_config_calculated {analysis_type} {
        variable last_config
        set last_config($analysis_type) [get_config_fingerprint $analysis_type]
    }

    # Clear cached config for specific analysis type
    proc clear_config_cache {analysis_type} {
        variable last_config
        set last_config($analysis_type) ""
    }
    
    # proc get_selection_string {} {
    #     return "segname [get segmentName] and [get selectionText]"
    # }

    proc show_all {} {
        variable settings
        puts "All settings:"
        foreach {key val} [array get settings] {
            puts "  $key = $val"
        }
    }
}