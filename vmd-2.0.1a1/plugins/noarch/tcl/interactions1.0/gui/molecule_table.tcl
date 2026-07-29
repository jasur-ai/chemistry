################################################################################
# Molecule Table Module
# Multi-molecule selection and status display
################################################################################

namespace eval ::Interactions::MoleculeTable {
    variable tree ""
    variable frame ""
    variable selected_molecules {}
}

################################################################################
# Creation
################################################################################

proc ::Interactions::MoleculeTable::create {parent} {
    variable tree
    variable frame

    set frame [ttk::labelframe $parent.molecules -text "Molecules" -padding {8 8 8 8}]

    # Create treeview
    set tree [ttk::treeview $frame.tree -columns {molid name frames status} \
        -show headings -height 4 -selectmode extended]

    # Configure columns
    $tree heading molid -text "ID"
    $tree heading name -text "Name"
    $tree heading frames -text "Frames"
    $tree heading status -text "Status"

    $tree column molid -width 40 -anchor center
    $tree column name -width 120 -anchor w
    $tree column frames -width 60 -anchor center
    $tree column status -width 80 -anchor center

    # Scrollbar
    set vsb [ttk::scrollbar $frame.vsb -orient vertical -command "$tree yview"]
    $tree configure -yscrollcommand "$vsb set"

    grid $tree -row 0 -column 0 -sticky nsew
    grid $vsb -row 0 -column 1 -sticky ns

    grid rowconfigure $frame 0 -weight 1
    grid columnconfigure $frame 0 -weight 1

    # Bind selection change
    bind $tree <<TreeviewSelect>> [namespace code on_selection_changed]

    # Populate initially
    refresh

    return $frame
}

################################################################################
# Data Management
################################################################################

proc ::Interactions::MoleculeTable::refresh {} {
    variable tree

    if {$tree eq "" || ![winfo exists $tree]} {
        return
    }

    # Clear existing items
    $tree delete [$tree children {}]

    # Get all molecules
    set molids [molinfo list]

    foreach molid $molids {
        set name [molinfo $molid get name]
        set frames [molinfo $molid get numframes]

        # Truncate long names
        if {[string length $name] > 20} {
            set name "[string range $name 0 17]..."
        }

        # Check if cached
        set status "ready"
        if {[::Interactions::Data::has_cached $molid]} {
            set status "cached"
        }

        $tree insert {} end -id $molid -values [list $molid $name $frames $status]
    }

    # Select top molecule by default
    if {[llength $molids] > 0} {
        set top [molinfo top]
        if {$top >= 0} {
            $tree selection set $top
        }
    }
}

proc ::Interactions::MoleculeTable::on_selection_changed {} {
    variable tree
    variable selected_molecules

    set selected_molecules [$tree selection]

    if {[llength $selected_molecules] == 1} {
        set molid [lindex $selected_molecules 0]
        # If cached results exist, load them
        if {[::Interactions::Data::has_cached $molid]} {
            ::Interactions::Data::load_from_cache $molid
            # Refresh all displays
            catch {::Interactions::Tabs::refresh_table}
            catch {::Interactions::Tabs::draw_timeline_plot}
            catch {::Interactions::Tabs::draw_pair_timeline}
            catch {::Interactions::Tabs::draw_histogram}
            catch {::Interactions::Tabs::draw_barplot}
            catch {::Interactions::Tabs::draw_heatmap}
            catch {::Interactions::Tabs::draw_network}
            catch {::Interactions::Tabs::draw_chord}
        }
    }
}

proc ::Interactions::MoleculeTable::get_selected_molecules {} {
    variable selected_molecules
    return $selected_molecules
}

proc ::Interactions::MoleculeTable::get_selected_count {} {
    variable selected_molecules
    return [llength $selected_molecules]
}

proc ::Interactions::MoleculeTable::set_status {molid status} {
    variable tree

    if {$tree eq "" || ![winfo exists $tree]} {
        return
    }

    if {[$tree exists $molid]} {
        set values [$tree item $molid -values]
        lset values 3 $status
        $tree item $molid -values $values
    }

    update idletasks
}

puts "Interactions::MoleculeTable module loaded"
