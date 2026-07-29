################################################################################
# wRMSD Tab Module
################################################################################
namespace eval ::RMSDTK::Tabs {
    # Widget references for molecule selector
    variable wrmsd_mol_selector_frame ""
    variable wrmsd_mol_combobox ""
    variable wrmsd_cached_mols {}

    proc create_wrmsd_tab {notebook} {
        variable wrmsd_mol_selector_frame
        variable wrmsd_mol_combobox

        set tab [ttk::frame $notebook.wrmsd -padding 0]
        $notebook add $tab -text "wRMSD"

        # Row 0: Molecule selector (hidden by default)
        # Row 1: Plot area (frame to contain plot)
        grid rowconfigure $tab 0 -weight 0
        grid rowconfigure $tab 1 -weight 1
        grid columnconfigure $tab 0 -weight 1

        # Create molecule selector frame (initially hidden)
        set wrmsd_mol_selector_frame [ttk::frame $tab.mol_selector]

        ttk::label $wrmsd_mol_selector_frame.label -text "Molecule:" -font BodyFont
        set wrmsd_mol_combobox [ttk::combobox $wrmsd_mol_selector_frame.combo \
            -state readonly -width 30 -font BodyFont]

        # Layout inside selector frame
        pack $wrmsd_mol_selector_frame.label -side left -padx {5 2}
        pack $wrmsd_mol_combobox -side left -padx {2 5} -fill x -expand 1

        # Info label
        ttk::label $wrmsd_mol_selector_frame.info -text "(Switch between cached results)" \
            -font BodyFont -foreground gray
        pack $wrmsd_mol_selector_frame.info -side left -padx {10 5}

        # Bind selection change
        bind $wrmsd_mol_combobox <<ComboboxSelected>> \
            [list ::RMSDTK::Tabs::on_wrmsd_mol_selected %W]

        # Note: selector frame is NOT gridded initially - will be shown when needed

        # Create a container frame for the plot (so we can control grid row)
        set plot_container [ttk::frame $tab.plot_container]
        grid $plot_container -row 1 -column 0 -sticky nsew

        # Configure plot container
        grid rowconfigure $plot_container 0 -weight 1
        grid columnconfigure $plot_container 0 -weight 1

        # Create plot inside the container - create_plot handles placeholder and layout
        set plot [::RMSDTK::Plots::create_plot wrmsd $plot_container \
            "wRMSD Plot" "Residue" "RMSF (Å)"]

        return $tab
    }

    # Update the wRMSD molecule selector with cached molecules
    proc update_wrmsd_mol_selector {mol_list current_mol} {
        variable wrmsd_mol_selector_frame
        variable wrmsd_mol_combobox
        variable wrmsd_cached_mols

        if {$wrmsd_mol_combobox eq "" || ![winfo exists $wrmsd_mol_combobox]} {
            return
        }

        set wrmsd_cached_mols $mol_list

        # Build display values: "ID: Name"
        set display_values {}
        foreach molid $mol_list {
            set name [molinfo $molid get name]
            if {[string length $name] > 25} {
                set name "[string range $name 0 22]..."
            }
            lappend display_values "$molid: $name"
        }

        $wrmsd_mol_combobox configure -values $display_values

        # Set current selection
        set idx [lsearch $mol_list $current_mol]
        if {$idx >= 0} {
            $wrmsd_mol_combobox current $idx
        }

        # Show the selector frame
        set parent [winfo parent $wrmsd_mol_selector_frame]
        grid $wrmsd_mol_selector_frame -row 0 -column 0 -sticky ew -padx 5 -pady {5 2}
    }

    # Hide the wRMSD molecule selector
    proc hide_wrmsd_mol_selector {} {
        variable wrmsd_mol_selector_frame
        variable wrmsd_cached_mols

        if {$wrmsd_mol_selector_frame ne "" && [winfo exists $wrmsd_mol_selector_frame]} {
            grid forget $wrmsd_mol_selector_frame
        }
        set wrmsd_cached_mols {}
    }

    # Handle wRMSD molecule selection change
    proc on_wrmsd_mol_selected {widget} {
        variable wrmsd_cached_mols

        set idx [$widget current]
        if {$idx < 0 || $idx >= [llength $wrmsd_cached_mols]} {
            return
        }

        set molid [lindex $wrmsd_cached_mols $idx]

        # Load cached results and display (without recalculating)
        if {[::RMSDTK::Data::load_wrmsd_from_cache $molid]} {
            ::RMSDTK::Plots::display_wrmsd
            puts "Switched wRMSD display to molecule $molid"
        }
    }
}