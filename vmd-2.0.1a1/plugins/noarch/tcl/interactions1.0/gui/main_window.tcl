################################################################################
# Main Window Module
# Creates and manages the main plugin window
################################################################################

namespace eval ::Interactions::GUI {
    variable main_frame ""
    variable notebook ""
    variable molecule_after_id ""
}

################################################################################
# Main Window Creation
################################################################################

proc ::Interactions::GUI::create_main_window {} {
    variable main_frame
    variable notebook

    # Create toplevel window
    set w .interactions
    if {[winfo exists $w]} {
        wm deiconify $w
        raise $w
        return $w
    }

    toplevel $w
    wm title $w "Interactions Analysis"

    # Set window size constraints
    lassign [::Interactions::Theme::get_window_min_size] min_w min_h
    lassign [::Interactions::Theme::get_window_default_size] def_w def_h
    wm minsize $w $min_w $min_h
    wm geometry $w "${def_w}x${def_h}"

    # Store window reference
    ::Interactions::set_window $w

    # Status bar at bottom (pack first so it's always visible)
    set statusbar [::Interactions::StatusBar::create $w]
    pack $statusbar -fill x -side bottom

    # Main container
    set main_frame [ttk::frame $w.main]
    pack $main_frame -fill both -expand 1

    # Create panedwindow (left: config, right: results)
    set paned [ttk::panedwindow $main_frame.paned -orient horizontal]
    pack $paned -fill both -expand 1

    ::Interactions::set_paned $paned

    # Left pane - Input configuration
    set left_min [::Interactions::Theme::get_left_pane_min]
    set left_pane [ttk::frame $paned.left -width $left_min]
    # Prevent children from shrinking the frame below its requested width
    pack propagate $left_pane 0
    $paned add $left_pane -weight 0

    # Create input sections
    set input_container [::Interactions::Input::create $left_pane]
    pack $input_container -fill both -expand 1

    # Right pane - Results area
    set right_pane [ttk::frame $paned.right]
    $paned add $right_pane -weight 1

    # Toolbar at top of right pane
    set toolbar [::Interactions::Controls::create_toolbar $right_pane]
    pack $toolbar -fill x

    # Filter bar below toolbar
    set filter_bar [::Interactions::Controls::create_filter_bar $right_pane]
    pack $filter_bar -fill x

    # Notebook for tabs
    set notebook [ttk::notebook $right_pane.notebook]
    pack $notebook -fill both -expand 1 -padx 2 -pady 2

    # Create tabs
    ::Interactions::Tabs::create_table_tab $notebook
    ::Interactions::Tabs::create_timeline_tab $notebook
    ::Interactions::Tabs::create_pair_timeline_tab $notebook
    ::Interactions::Tabs::create_histogram_tab $notebook
    ::Interactions::Tabs::create_barplot_tab $notebook
    ::Interactions::Tabs::create_heatmap_tab $notebook
    ::Interactions::Tabs::create_network_tab $notebook
    ::Interactions::Tabs::create_chord_tab $notebook

    # Register notebook with controls
    ::Interactions::Controls::set_notebook $notebook

    # Bind tab change
    bind $notebook <<NotebookTabChanged>> [list ::Interactions::GUI::on_tab_changed]

    # Set sash position once the paned window is mapped (Linux needs this;
    # "after 100" fires before the widget is on-screen and gets ignored).
    bind $paned <Map> [list ::Interactions::GUI::init_sash $paned $left_min]

    # Enforce minimum left pane width on sash drag
    bind $paned <B1-Motion> [list ::Interactions::GUI::enforce_sash_min $paned $left_min]

    # Handle window close
    wm protocol $w WM_DELETE_WINDOW [list ::Interactions::GUI::on_close]

    # Track VMD molecule changes
    setup_molecule_trace

    # Initial refresh
    after 200 [list ::Interactions::Input::refresh]

    return $w
}

################################################################################
# Event Handlers
################################################################################

proc ::Interactions::GUI::on_tab_changed {} {
    # Can be used to refresh specific tab content
    set tab [::Interactions::Controls::get_active_tab]
    # Tab changed - can trigger tab-specific refresh here
}

proc ::Interactions::GUI::on_close {} {
    variable molecule_after_id

    # Remove molecule trace
    catch {
        global vmd_molecule
        trace remove variable vmd_molecule write [namespace code on_molecule_changed]
    }

    # Cancel any pending after callbacks
    if {$molecule_after_id ne ""} {
        after cancel $molecule_after_id
        set molecule_after_id ""
    }

    # Destroy tooltip windows that may have been created at root level
    foreach tip {.heatmap_tooltip .network_tooltip .chord_tooltip
                 .pair_timeline_tooltip} {
        catch {destroy $tip}
    }

    set w [::Interactions::get_window]
    if {$w ne "" && [winfo exists $w]} {
        destroy $w
    }
    ::Interactions::set_window ""
}

################################################################################
# Molecule Tracking
################################################################################

proc ::Interactions::GUI::setup_molecule_trace {} {
    # Remove any existing trace first to prevent accumulation
    catch {
        global vmd_molecule
        trace remove variable vmd_molecule write [namespace code on_molecule_changed]
    }

    # Trace VMD molecule changes to update UI
    global vmd_molecule
    trace add variable vmd_molecule write [namespace code on_molecule_changed]
}

proc ::Interactions::GUI::on_molecule_changed {args} {
    variable molecule_after_id

    # Cancel any previously scheduled refresh (debounce)
    if {$molecule_after_id ne ""} {
        after cancel $molecule_after_id
    }

    # Schedule a new refresh
    set molecule_after_id [after 100 [list ::Interactions::Input::refresh]]
}

################################################################################
# Sash Constraint
################################################################################

proc ::Interactions::GUI::init_sash {paned min_pos} {
    # Unbind so this only fires once
    bind $paned <Map> {}
    # Let the geometry settle, then force the sash position.
    # Two staggered attempts cover slow window managers.
    after idle [list after 50 [list ::Interactions::GUI::_set_sash $paned $min_pos]]
    after 200 [list ::Interactions::GUI::_set_sash $paned $min_pos]
}

proc ::Interactions::GUI::_set_sash {paned min_pos} {
    if {![winfo exists $paned]} return
    catch {$paned sashpos 0 $min_pos}
}

proc ::Interactions::GUI::enforce_sash_min {paned min_pos} {
    if {[catch {$paned sashpos 0} pos]} return
    if {$pos < $min_pos} {
        $paned sashpos 0 $min_pos
    }
}

################################################################################
# Accessors
################################################################################

proc ::Interactions::GUI::get_window {} {
    return [::Interactions::get_window]
}

proc ::Interactions::GUI::get_notebook {} {
    variable notebook
    return $notebook
}

puts "Interactions::GUI module loaded"
