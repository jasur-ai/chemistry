################################################################################
# Data Management Module
################################################################################

namespace eval ::RMSDTK::Data {
    # Data storage
    variable storage

    # wrmsd_residues, heatmap_residues are the same thing, they will be replaced by "residues"
    array set storage {
        rmsd {}
        rmsf {}
        wrmsd {}
        wrmsd_windows {}
        heatmap_data {}
        heatmap_windows {}
        residues {}
        resinfo {}
        selected_molecules {}
        multi_rmsd {}
        multi_rmsf {}
        multi_wrmsd {}
        molecule_colors {}
    }

    # Per-molecule cache for analyses that only work with one trajectory at a time
    # Structure: dict keyed by molid -> {data windows residues resinfo}
    variable wrmsd_cache
    array set wrmsd_cache {}

    variable heatmap_cache
    array set heatmap_cache {}

    # Track which molecule's results are currently displayed
    variable current_wrmsd_molid ""
    variable current_heatmap_molid ""
    
    # Observer pattern for data changes
    variable observers {}
    
    proc store {type data} {
        variable storage
        set storage($type) $data
        notify_observers $type $data
    }
    
    proc retrieve {type} {
        variable storage
        if {[info exists storage($type)]} {
            return $storage($type)
        }
        return {}
    }
    
    proc clear {type} {
        variable storage
        if {$type eq "all"} {
            foreach key [array names storage] {
                set storage($key) {}
            }
        } elseif {[info exists storage($type)]} {
            set storage($type) {}
        }
        notify_observers $type {}
    }
    
    proc exists {type} {
        variable storage
        return [expr {[info exists storage($type)] && [llength $storage($type)] > 0}]
    }
    
    proc add_observer {callback} {
        variable observers
        lappend observers $callback
    }
    
    proc notify_observers {type data} {
        variable observers
        foreach observer $observers {
            catch {$observer $type $data}
        }
    }
    
    proc get_statistics {type} {
        set data [retrieve $type]
        if {[llength $data] == 0} {
            return {}
        }
        
        # Flatten if needed
        set values {}
        if {$type eq "heatmap_data"} {
            foreach windowData $data {
                foreach value $windowData {
                    lappend values $value
                }
            }
        } else {
            set values $data
        }
        
        set stats [dict create]
        dict set stats count [llength $values]
        
        set minmax [::RMSDTK::Math::find_min_max $values]
        dict set stats min [lindex $minmax 0]
        dict set stats max [lindex $minmax 1]
        dict set stats mean [::RMSDTK::Math::calculate_mean $values]
        dict set stats stddev [::RMSDTK::Math::calculate_stddev $values]
        
        dict set stats median [::RMSDTK::Math::calculate_median $values]
        
        return $stats
    }


    # Update functions
    proc update_residues {} {
        variable residues
        set selString [::RMSDTK::Config::get activeSelection]
        set sel [atomselect top $selString]
        set residues [lsort -unique -integer [$sel get residue] ]
        set resinfo [ lsort -unique -integer -index 0 [$sel get {residue resid resname chain}] ]
        $sel delete
        store residues $residues
       	store resinfo $resinfo
    }

    # Update residues for a specific molecule
    proc update_residues_for_mol {molid} {
        set selString [::RMSDTK::Config::get activeSelection]
        set sel [atomselect $molid $selString frame 0]
        set residues [lsort -unique -integer [$sel get residue]]
        set resinfo [lsort -unique -integer -index 0 [$sel get {residue resid resname chain}]]
        $sel delete
        return [list $residues $resinfo]
    }

    #===========================================================================
    # Per-molecule cache management for wRMSD and Heatmap
    #===========================================================================

    # Store wRMSD results for a specific molecule
    proc cache_wrmsd {molid data windows residues resinfo} {
        variable wrmsd_cache
        set wrmsd_cache($molid) [dict create \
            data $data \
            windows $windows \
            residues $residues \
            resinfo $resinfo \
            timestamp [clock seconds]]
        puts "Cached wRMSD results for molecule $molid"
    }

    # Store Heatmap results for a specific molecule
    proc cache_heatmap {molid data windows residues resinfo} {
        variable heatmap_cache
        set heatmap_cache($molid) [dict create \
            data $data \
            windows $windows \
            residues $residues \
            resinfo $resinfo \
            timestamp [clock seconds]]
        puts "Cached Heatmap results for molecule $molid"
    }

    # Get cached wRMSD results for a molecule
    proc get_cached_wrmsd {molid} {
        variable wrmsd_cache
        if {[info exists wrmsd_cache($molid)]} {
            return $wrmsd_cache($molid)
        }
        return {}
    }

    # Get cached Heatmap results for a molecule
    proc get_cached_heatmap {molid} {
        variable heatmap_cache
        if {[info exists heatmap_cache($molid)]} {
            return $heatmap_cache($molid)
        }
        return {}
    }

    # Check if wRMSD cache exists for a molecule
    proc has_cached_wrmsd {molid} {
        variable wrmsd_cache
        return [info exists wrmsd_cache($molid)]
    }

    # Check if Heatmap cache exists for a molecule
    proc has_cached_heatmap {molid} {
        variable heatmap_cache
        return [info exists heatmap_cache($molid)]
    }

    # Get list of molecules with cached wRMSD results
    proc get_wrmsd_cached_molecules {} {
        variable wrmsd_cache
        return [lsort -integer [array names wrmsd_cache]]
    }

    # Get list of molecules with cached Heatmap results
    proc get_heatmap_cached_molecules {} {
        variable heatmap_cache
        return [lsort -integer [array names heatmap_cache]]
    }

    # Load wRMSD results from cache into active storage for display
    proc load_wrmsd_from_cache {molid} {
        variable wrmsd_cache
        variable current_wrmsd_molid

        if {![info exists wrmsd_cache($molid)]} {
            puts "No cached wRMSD results for molecule $molid"
            return 0
        }

        set cached $wrmsd_cache($molid)
        store wrmsd [dict get $cached data]
        store wrmsd_windows [dict get $cached windows]
        store residues [dict get $cached residues]
        store resinfo [dict get $cached resinfo]

        set current_wrmsd_molid $molid
        puts "Loaded wRMSD results from cache for molecule $molid"
        return 1
    }

    # Load Heatmap results from cache into active storage for display
    proc load_heatmap_from_cache {molid} {
        variable heatmap_cache
        variable current_heatmap_molid

        if {![info exists heatmap_cache($molid)]} {
            puts "No cached Heatmap results for molecule $molid"
            return 0
        }

        set cached $heatmap_cache($molid)
        store heatmap_data [dict get $cached data]
        store heatmap_windows [dict get $cached windows]
        store residues [dict get $cached residues]
        store resinfo [dict get $cached resinfo]

        set current_heatmap_molid $molid
        puts "Loaded Heatmap results from cache for molecule $molid"
        return 1
    }

    # Get current displayed molecule for wRMSD
    proc get_current_wrmsd_molid {} {
        variable current_wrmsd_molid
        return $current_wrmsd_molid
    }

    # Get current displayed molecule for Heatmap
    proc get_current_heatmap_molid {} {
        variable current_heatmap_molid
        return $current_heatmap_molid
    }

    # Clear wRMSD cache for a molecule or all
    proc clear_wrmsd_cache {{molid "all"}} {
        variable wrmsd_cache
        variable current_wrmsd_molid

        if {$molid eq "all"} {
            array unset wrmsd_cache *
            set current_wrmsd_molid ""
            puts "Cleared all wRMSD cache"
        } elseif {[info exists wrmsd_cache($molid)]} {
            unset wrmsd_cache($molid)
            if {$current_wrmsd_molid eq $molid} {
                set current_wrmsd_molid ""
            }
            puts "Cleared wRMSD cache for molecule $molid"
        }
    }

    # Clear Heatmap cache for a molecule or all
    proc clear_heatmap_cache {{molid "all"}} {
        variable heatmap_cache
        variable current_heatmap_molid

        if {$molid eq "all"} {
            array unset heatmap_cache *
            set current_heatmap_molid ""
            puts "Cleared all Heatmap cache"
        } elseif {[info exists heatmap_cache($molid)]} {
            unset heatmap_cache($molid)
            if {$current_heatmap_molid eq $molid} {
                set current_heatmap_molid ""
            }
            puts "Cleared Heatmap cache for molecule $molid"
        }
    }
}
