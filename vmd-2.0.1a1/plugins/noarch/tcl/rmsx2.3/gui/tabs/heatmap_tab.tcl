################################################################################
# Heatmap Tab Module - Auto-fit Image Mode
################################################################################

namespace eval ::RMSDTK::Tabs {
    # Widget references for heatmap molecule selector
    variable heatmap_mol_selector_frame ""
    variable heatmap_mol_combobox ""
    variable heatmap_cached_mols {}

    #===========================================================================
    # Auto-fit Heatmap Tab (Image Mode)
    #===========================================================================

    proc create_heatmap_autofit_tab {notebook} {
        variable heatmap_mol_selector_frame
        variable heatmap_mol_combobox

        set heatmapFrame [frame $notebook.heatmap_autofit]
        $notebook add $heatmapFrame -text "Heatmap"

        # Configure grid for expansion with color bar on the right
        # Row 0: Molecule selector (hidden by default)
        # Row 1: Main content row expands
        grid rowconfigure $heatmapFrame 0 -weight 0    ;# Molecule selector row
        grid rowconfigure $heatmapFrame 1 -weight 1    ;# Main content row expands
        grid columnconfigure $heatmapFrame 0 -weight 1 ;# Canvas column expands
        grid columnconfigure $heatmapFrame 1 -weight 0 ;# Color bar column fixed

        # Create molecule selector frame (initially hidden)
        set heatmap_mol_selector_frame [ttk::frame $heatmapFrame.mol_selector]

        ttk::label $heatmap_mol_selector_frame.label -text "Molecule:" -font BodyFont
        set heatmap_mol_combobox [ttk::combobox $heatmap_mol_selector_frame.combo \
            -state readonly -width 30 -font BodyFont]

        pack $heatmap_mol_selector_frame.label -side left -padx {5 2}
        pack $heatmap_mol_combobox -side left -padx {2 5} -fill x -expand 1

        ttk::label $heatmap_mol_selector_frame.info -text "(Switch between cached results)" \
            -font BodyFont -foreground gray
        pack $heatmap_mol_selector_frame.info -side left -padx {10 5}

        # Bind selection change
        bind $heatmap_mol_combobox <<ComboboxSelected>> \
            [list ::RMSDTK::Tabs::on_heatmap_mol_selected %W]

        # Frame to hold canvas (no scrollbars for auto-fit)
        set canvasFrame [frame $heatmapFrame.canvas_frame]
        grid $canvasFrame -row 1 -column 0 -sticky nsew -padx 2 -pady 2

        # Configure canvas frame grid
        grid rowconfigure $canvasFrame 0 -weight 1
        grid columnconfigure $canvasFrame 0 -weight 1

        # Canvas for heatmap (auto-fits to available space)
        set canvas [canvas $canvasFrame.canvas -bg white \
            -highlightthickness 0 -width 100 -height 100]
        grid $canvas -row 0 -column 0 -sticky nsew

        # Register canvas with Heatmap module
        ::RMSDTK::Heatmap::set_canvas_autofit $canvas

        # Bind resize event to redraw heatmap when canvas size changes
        bind $canvas <Configure> [list ::RMSDTK::Tabs::on_heatmap_autofit_resize %w %h]

        # Show initial placeholder message
        after idle [list ::RMSDTK::Heatmap::draw_no_data_message $canvas]

        # Vertical color bar frame on the right
        set colorBarFrame [frame $heatmapFrame.colorbar_frame]
        grid $colorBarFrame -row 1 -column 1 -sticky ns -padx 2 -pady 2

        # Color bar title at top
        ttk::label $colorBarFrame.label -text "RMSF\n(Å)" -style Header.TLabel -justify center
        pack $colorBarFrame.label -side top -pady 5

        # Vertical color bar canvas with scaled width
        set colorbar_width [::RMSDTK::Theme::get_colorbar_width]
        set colorBar [canvas $colorBarFrame.colorbar -width $colorbar_width -height 300]
        pack $colorBar -side top -fill y -expand 1 -pady 5

        ::RMSDTK::Heatmap::set_colorbar_autofit $colorBar
    }

    #===========================================================================
    # Event Handlers
    #===========================================================================

    # Resize handling with debouncing for auto-fit heatmap
    variable heatmap_resize_after_id ""
    variable heatmap_last_size {0 0}

    proc on_heatmap_autofit_resize {width height} {
        variable heatmap_resize_after_id
        variable heatmap_last_size

        # Skip if size hasn't meaningfully changed (avoid spurious events)
        set last_w [lindex $heatmap_last_size 0]
        set last_h [lindex $heatmap_last_size 1]
        if {abs($width - $last_w) < 5 && abs($height - $last_h) < 5} {
            return
        }

        set heatmap_last_size [list $width $height]

        # Cancel any pending resize
        if {$heatmap_resize_after_id ne ""} {
            catch {after cancel $heatmap_resize_after_id}
        }

        # Debounce: wait 150ms before redrawing (longer than plots since heatmaps are heavier)
        set heatmap_resize_after_id [after 150 [list ::RMSDTK::Tabs::do_heatmap_autofit_resize]]
    }

    proc do_heatmap_autofit_resize {} {
        variable heatmap_resize_after_id
        set heatmap_resize_after_id ""

        # Only redraw if there's actual data
        if {[::RMSDTK::Data::exists heatmap_data]} {
            ::RMSDTK::Heatmap::draw_autofit
        }
    }

    #===========================================================================
    # Heatmap Molecule Selector Functions
    #===========================================================================

    # Update the Heatmap molecule selector with cached molecules
    proc update_heatmap_mol_selector {mol_list current_mol} {
        variable heatmap_mol_selector_frame
        variable heatmap_mol_combobox
        variable heatmap_cached_mols

        if {$heatmap_mol_combobox eq "" || ![winfo exists $heatmap_mol_combobox]} {
            return
        }

        set heatmap_cached_mols $mol_list

        # Build display values: "ID: Name"
        set display_values {}
        foreach molid $mol_list {
            set name [molinfo $molid get name]
            if {[string length $name] > 25} {
                set name "[string range $name 0 22]..."
            }
            lappend display_values "$molid: $name"
        }

        $heatmap_mol_combobox configure -values $display_values

        # Set current selection
        set idx [lsearch $mol_list $current_mol]
        if {$idx >= 0} {
            $heatmap_mol_combobox current $idx
        }

        # Show the selector frame
        grid $heatmap_mol_selector_frame -row 0 -column 0 -columnspan 2 -sticky ew -padx 5 -pady {5 2}
    }

    # Hide the Heatmap molecule selector
    proc hide_heatmap_mol_selector {} {
        variable heatmap_mol_selector_frame
        variable heatmap_cached_mols

        if {$heatmap_mol_selector_frame ne "" && [winfo exists $heatmap_mol_selector_frame]} {
            grid forget $heatmap_mol_selector_frame
        }
        set heatmap_cached_mols {}
    }

    # Handle Heatmap molecule selection change
    proc on_heatmap_mol_selected {widget} {
        variable heatmap_cached_mols

        set idx [$widget current]
        if {$idx < 0 || $idx >= [llength $heatmap_cached_mols]} {
            return
        }

        set molid [lindex $heatmap_cached_mols $idx]

        # Load cached results and redraw heatmap
        if {[::RMSDTK::Data::load_heatmap_from_cache $molid]} {
            ::RMSDTK::Heatmap::draw_autofit
            puts "Switched Heatmap display to molecule $molid"
        }
    }
}
