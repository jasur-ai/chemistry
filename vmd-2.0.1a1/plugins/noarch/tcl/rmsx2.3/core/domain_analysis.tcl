################################################################################
# Domain-Specific RMSD Analysis Module
# Enables separate RMSD calculation for different domains/chains/segments
################################################################################

namespace eval ::RMSDTK::Domain {

    # Calculate RMSD for multiple domains
    # domain_selections is a dict: {domain1 "selection1" domain2 "selection2" ...}
    proc calculate_domain_rmsd {domain_selections} {
        set refFrame [::RMSDTK::Input::get_actual_ref_frame]
        set nframes [::RMSDTK::Trajectory::get_frame_count]
        set start [::RMSDTK::Config::get trajectoryStart]
        set end [::RMSDTK::Config::get trajectoryEnd]
        set step [::RMSDTK::Config::get trajectoryStep]

        # Validate frame range
        if {$start < 0} { set start 0 }
        if {$end < 0 || $end >= $nframes} { set end [expr {$nframes - 1}] }

        puts "========================================="
        puts "Domain RMSD Analysis"
        puts "========================================="
        puts "Reference frame: $refFrame"
        puts "Trajectory range: $start to $end (step $step)"
        puts "Number of domains: [dict size $domain_selections]"
        puts ""

        set results [dict create]

        dict for {domain_name sel_string} $domain_selections {
            puts "Analyzing domain: $domain_name"
            puts "  Selection: $sel_string"

            set ref [atomselect top $sel_string frame $refFrame]
            set sel [atomselect top $sel_string]

            # Fit trajectory on this domain
            ::RMSDTK::Trajectory::fit start $start end $end step $step \
                refFrame $refFrame alignSelection $sel_string

            set rmsdData {}
            set frameIndex 0
            for {set i $start} {$i <= $end} {incr i $step} {
                $sel frame $i
                set rmsd_value [measure rmsd $sel $ref]
                lappend rmsdData $rmsd_value
                incr frameIndex
            }

            $sel delete
            $ref delete

            dict set results $domain_name $rmsdData
            puts "  RMSD calculation complete: [llength $rmsdData] values"
            puts "  RMSD range: [format "%.2f" [::RMSDTK::Math::find_min $rmsdData]] - [format "%.2f" [::RMSDTK::Math::find_max $rmsdData]] Å"
            puts ""
        }

        ::RMSDTK::Data::store domain_rmsd $results
        puts "Domain RMSD analysis complete"
        puts "========================================="

        return $results
    }

    # Quick domain analysis for common cases - analyze each chain separately
    proc calculate_chain_rmsd {} {
        # Auto-detect chains and calculate RMSD for each
        set sel [atomselect top "protein"]
        set chains [lsort -unique [$sel get chain]]
        $sel delete

        if {[llength $chains] == 0} {
            error "No protein chains found in molecule"
        }

        puts "Detected [llength $chains] chain(s): [join $chains {, }]"

        set domain_selections [dict create]
        foreach chain $chains {
            dict set domain_selections "Chain_$chain" "protein and chain $chain"
        }

        return [calculate_domain_rmsd $domain_selections]
    }

    # Analyze specified residue ranges as domains
    proc calculate_residue_range_rmsd {ranges} {
        # ranges is a dict: {domain1 {start end} domain2 {start end} ...}
        set domain_selections [dict create]

        dict for {domain_name range} $ranges {
            lassign $range start_res end_res
            set selection "protein and resid $start_res to $end_res"
            dict set domain_selections $domain_name $selection
        }

        return [calculate_domain_rmsd $domain_selections]
    }

    # Get statistics for all domains
    proc get_domain_statistics {} {
        set domain_rmsd [::RMSDTK::Data::retrieve domain_rmsd]
        if {[dict size $domain_rmsd] == 0} {
            error "No domain RMSD data available. Run domain analysis first."
        }

        set stats [dict create]

        dict for {domain_name rmsd_data} $domain_rmsd {
            set domain_stats [dict create]
            dict set domain_stats min [::RMSDTK::Math::find_min $rmsd_data]
            dict set domain_stats max [::RMSDTK::Math::find_max $rmsd_data]
            dict set domain_stats mean [::RMSDTK::Math::calculate_mean $rmsd_data]
            dict set domain_stats median [::RMSDTK::Math::calculate_median $rmsd_data]
            dict set domain_stats stddev [::RMSDTK::Math::calculate_stddev $rmsd_data]

            dict set stats $domain_name $domain_stats
        }

        return $stats
    }

    # Export domain RMSD data to CSV
    proc export_domain_rmsd_csv {filename} {
        set domain_rmsd [::RMSDTK::Data::retrieve domain_rmsd]
        if {[dict size $domain_rmsd] == 0} {
            error "No domain RMSD data available"
        }

        set start [::RMSDTK::Config::get trajectoryStart]
        set step [::RMSDTK::Config::get trajectoryStep]

        set fp [open $filename w]

        try {
            # Header
            puts -nonewline $fp "Frame"
            dict for {domain_name data} $domain_rmsd {
                puts -nonewline $fp ",$domain_name"
            }
            puts $fp ""

            # Data rows
            set nframes [llength [lindex [dict values $domain_rmsd] 0]]
            for {set i 0} {$i < $nframes} {incr i} {
                set frame [expr {$start + $i * $step}]
                puts -nonewline $fp "$frame"

                dict for {domain_name rmsd_data} $domain_rmsd {
                    set val [lindex $rmsd_data $i]
                    puts -nonewline $fp ",[format %.4f $val]"
                }
                puts $fp ""
            }

            puts "Domain RMSD data exported to: $filename"
        } finally {
            catch {close $fp}
        }
    }

    # Print domain RMSD summary
    proc print_summary {} {
        set stats [get_domain_statistics]

        puts "\n========================================="
        puts "Domain RMSD Summary"
        puts "========================================="

        dict for {domain_name domain_stats} $stats {
            puts "\n$domain_name:"
            puts "  Mean:   [format %.3f [dict get $domain_stats mean]] Å"
            puts "  Median: [format %.3f [dict get $domain_stats median]] Å"
            puts "  StdDev: [format %.3f [dict get $domain_stats stddev]] Å"
            puts "  Range:  [format %.3f [dict get $domain_stats min]] - [format %.3f [dict get $domain_stats max]] Å"
        }

        puts "========================================="
    }
}
