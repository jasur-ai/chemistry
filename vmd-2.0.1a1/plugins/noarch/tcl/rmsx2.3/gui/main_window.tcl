################################################################################
# Main Window Module - Modern Layout with Theme Integration
################################################################################

namespace eval ::RMSDTK::GUI {
    variable w ""
    variable notebook ""
    variable paned ""  ;# Panedwindow for adjustable left/right split

    # Widget variables for molecule selection
    variable moleculeCombobox ""
    variable currentMoleculeID -1

    # Track pending refresh to avoid race conditions
    variable refresh_pending ""

    proc create_main_window {} {
        variable w
        variable notebook
        variable paned
        variable moleculeCombobox

        if {[winfo exists $w]} {
            focus $w
            return $w
        }

        # Initialize the theme before creating widgets
        ::RMSDTK::Theme::init

        set w .rmsx
        toplevel $w
        wm title $w "RMSD Tool v$::RMSDTK::version"
        wm resizable $w 1 1

        # Use scaled window constraints from theme
        set min_size [::RMSDTK::Theme::get_window_min_size]
        set default_size [::RMSDTK::Theme::get_window_default_size]
        wm minsize $w [lindex $min_size 0] [lindex $min_size 1]
        wm geometry $w "[lindex $default_size 0]x[lindex $default_size 1]"

        # Set window background to panel color
        $w configure -bg [::RMSDTK::Theme::get_color panel_bg]

        # Root container with modern padding (8px grid)
        set padding [::RMSDTK::Theme::get_spacing 1]
        set c [ttk::frame $w.c -padding $padding]
        grid $c -sticky nsew
        grid rowconfigure $w 0 -weight 1
        grid columnconfigure $w 0 -weight 1

        # Create horizontal panedwindow for adjustable left/right split
        set paned [ttk::panedwindow $c.paned -orient horizontal]
        grid $paned -row 0 -column 0 -sticky nsew

        # Create LEFT PANE - Configuration sections (fixed width on resize)
        set left_pane [ttk::frame $paned.left_pane]

        # Configure left pane layout
        grid rowconfigure $left_pane 0 -weight 1    ;# input sections expand to fill
        grid columnconfigure $left_pane 0 -weight 1

        # Create input options in left pane (fills entire left pane now)
        set input_sections [::RMSDTK::Input::create_input_sections $left_pane]
        grid $input_sections -row 0 -column 0 -sticky nsew

        # Create RIGHT PANE - Toolbar + Results (expands on resize)
        set right_pane [ttk::frame $paned.right_pane]

        # Configure right pane layout - toolbar fixed, notebook expands
        grid rowconfigure $right_pane 0 -weight 0    ;# toolbar fixed
        grid rowconfigure $right_pane 1 -weight 1    ;# notebook expands
        grid columnconfigure $right_pane 0 -weight 1

        # Modern toolbar with ribbon-style background
        set toolbar [::RMSDTK::Controls::create_toolbar $right_pane]
        grid $toolbar -row 0 -column 0 -sticky ew -pady [list 0 $padding]

        # Notebook for tabs in right pane
        set notebook [ttk::notebook $right_pane.nb]
        grid $notebook -row 1 -column 0 -sticky nsew
        grid columnconfigure $notebook 0 -weight 1

        # Bind tab change event for dynamic button states
        bind $notebook <<NotebookTabChanged>> {
            ::RMSDTK::Controls::on_tab_changed
        }

        # Add panes to panedwindow
        # Left pane: weight 0 = fixed width during window resize
        # Right pane: weight 1 = expands during window resize
        set left_min [::RMSDTK::Theme::get_left_pane_min]
        set right_min [::RMSDTK::Theme::get_right_pane_min]
        $paned add $left_pane -weight 0
        $paned add $right_pane -weight 1

        # Set initial sash position based on left pane minimum width + 5%
        # (defer to allow geometry to settle)
        set initial_left_width [expr {int($left_min * 1.05)}]
        after 50 [list ::RMSDTK::GUI::set_initial_sash_position $initial_left_width]

        # Create status bar below the panedwindow
        set statusBar [::RMSDTK::StatusBar::create $c]
        grid $statusBar -row 1 -column 0 -sticky ew -padx 0 -pady [list $padding 0]

        # Configure main container grid
        grid rowconfigure $c 0 -weight 1     ;# Panedwindow expands
        grid rowconfigure $c 1 -weight 0     ;# Status bar fixed
        grid columnconfigure $c 0 -weight 1  ;# Single column expands

        # Create tabs
        ::RMSDTK::Tabs::initialize_tabs $notebook

        # Initialize button states based on first tab
        after idle ::RMSDTK::Controls::on_tab_changed

        # Initialize molecule list after GUI is created
        after 100 [namespace code refresh_molecules]

        # Bind close event - only respond when main window is destroyed, not children
        # (Destroy events propagate from children to parents)
        bind $w <Destroy> {+ if {"%W" eq ".rmsx"} { ::RMSDTK::GUI::on_close } }

        # Register VMD trace to update molecule list when molecules change
        trace variable ::vmd_molecule w [namespace code vmd_molecule_changed]

        # Set initial status
        ::RMSDTK::StatusBar::idle "Ready - Select molecules and configure analysis options"

        return $w
    }

    # Set initial sash position for the panedwindow
    proc set_initial_sash_position {left_width} {
        variable paned

        if {![winfo exists $paned]} return

        # Get current window width to calculate appropriate sash position
        update idletasks
        catch {
            $paned sashpos 0 $left_width
        }
    }

    # Get the panedwindow widget (for external access if needed)
    proc get_paned {} {
        variable paned
        return $paned
    }

    # Refresh the molecule list in the combobox
    proc refresh_molecules {} {
        variable moleculeCombobox
        variable currentMoleculeID

        if {![winfo exists $moleculeCombobox]} return

        # Get the label widget if it exists
        set mol_label [winfo parent $moleculeCombobox].label

        # Build molecule list with ID and name
        set mol_list {}
        foreach mol [molinfo list] {
            set name [molinfo $mol get name]
            lappend mol_list "$mol: $name"
        }

        # Update combobox
        $moleculeCombobox configure -values $mol_list

        # Update label visibility
        if {[llength $mol_list] > 0} {
            # Hide the "no molecules" label
            if {[winfo exists $mol_label]} {
                grid remove $mol_label
            }

            # Select top molecule if nothing selected
            if {[$moleculeCombobox get] eq ""} {
                $moleculeCombobox current 0
                molecule_selected
            }
        } else {
            # Show the "no molecules" label
            if {[winfo exists $mol_label]} {
                grid $mol_label
            }
            $moleculeCombobox set ""
        }
    }

    # Handle molecule selection
    proc molecule_selected {} {
        variable moleculeCombobox
        variable currentMoleculeID

        set selection [$moleculeCombobox get]
        if {$selection eq ""} return

        # Extract molecule ID from "ID: name" format
        regexp {^(\d+):} $selection -> molid
        set currentMoleculeID $molid

        # Make it the top molecule
        mol top $molid

        # Store in config
        ::RMSDTK::Config::setval referenceMolecule $molid

        puts "Selected molecule: $molid - [molinfo $molid get name]"
        puts "  Frames: [molinfo $molid get numframes]"
        puts "  Atoms: [molinfo $molid get numatoms]"

        # Update status bar with molecule info
        set mol_name [molinfo $molid get name]
        set num_frames [molinfo $molid get numframes]
        set num_atoms [molinfo $molid get numatoms]
        ::RMSDTK::StatusBar::idle "Selected: $mol_name"
        ::RMSDTK::StatusBar::set_secondary "$num_frames frames, $num_atoms atoms"
    }

    # VMD callback when molecules change
    proc vmd_molecule_changed {args} {
        variable refresh_pending

        # Cancel any pending refresh to avoid race conditions
        if {$refresh_pending ne ""} {
            after cancel $refresh_pending
        }

        # Schedule new refresh and track the after ID
        set refresh_pending [after idle [namespace code refresh_molecules]]
    }

    proc on_close {} {
        variable w
        variable refresh_pending

        # Cancel any pending refresh
        if {$refresh_pending ne ""} {
            after cancel $refresh_pending
            set refresh_pending ""
        }

        # Clean up trace
        trace vdelete ::vmd_molecule w [namespace code vmd_molecule_changed]

        # Clean up input module trace
        catch {::RMSDTK::Input::cleanup}

        # Clean up molecule table
        catch {::RMSDTK::MoleculeTable::cleanup}

        ::RMSDTK::Plots::clear_all
        ::RMSDTK::Data::clear all
        ::RMSDTK::StatusBar::destroy
        if {$w ne "" && [winfo exists $w]} {
            destroy $w
        }
        set w ""
    }

    proc get_window {} {
        variable w
        return $w
    }

    proc get_notebook {} {
        variable notebook
        return $notebook
    }

    proc get_current_molecule {} {
        variable currentMoleculeID
        return $currentMoleculeID
    }
}
