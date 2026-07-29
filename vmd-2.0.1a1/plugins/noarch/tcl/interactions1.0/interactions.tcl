################################################################################
# Interactions Plugin for VMD
# Analyzes pair interactions (H-bonds, Salt bridges, Contacts) between selections
#
# Author: VMD Plugin Development
# Version: 1.0
################################################################################

package provide interactions 1.0

namespace eval ::Interactions {
    variable version "1.0"
    variable window ""
    variable paned ""

    # Plugin directory for sourcing modules
    variable plugin_dir [file dirname [info script]]

    # Base directory (used by icons module)
    variable basedir [file dirname [info script]]
}

################################################################################
# Module Loading
################################################################################

proc ::Interactions::load_modules {} {
    variable plugin_dir

    # Load in dependency order

    # 1. Utils (required by other modules)
    source [file join $plugin_dir utils config.tcl]
    source [file join $plugin_dir utils timing.tcl]
    source [file join $plugin_dir utils theme.tcl]
    source [file join $plugin_dir utils icons.tcl]

    # 2. Core modules
    source [file join $plugin_dir core data_manager.tcl]
    source [file join $plugin_dir core validation.tcl]
    source [file join $plugin_dir core analysis.tcl]

    # 3. Visualization modules
    source [file join $plugin_dir visualization colormap.tcl]
    source [file join $plugin_dir visualization plots.tcl]
    source [file join $plugin_dir visualization heatmap.tcl]

    # 4. Export modules
    source [file join $plugin_dir export export_manager.tcl]
    source [file join $plugin_dir export csv_export.tcl]
    source [file join $plugin_dir export image_export.tcl]
    source [file join $plugin_dir export svg_export.tcl]

    # 5. GUI modules (load last as they depend on others)
    source [file join $plugin_dir gui statusbar.tcl]
    source [file join $plugin_dir gui molecule_table.tcl]
    source [file join $plugin_dir gui tabs table_tab.tcl]
    source [file join $plugin_dir gui tabs timeline_tab.tcl]
    source [file join $plugin_dir gui tabs pair_timeline_tab.tcl]
    source [file join $plugin_dir gui tabs histogram_tab.tcl]
    source [file join $plugin_dir gui tabs barplot_tab.tcl]
    source [file join $plugin_dir gui tabs heatmap_tab.tcl]
    source [file join $plugin_dir gui tabs network_tab.tcl]
    source [file join $plugin_dir gui tabs chord_tab.tcl]
    source [file join $plugin_dir gui input.tcl]
    source [file join $plugin_dir gui controls.tcl]
    source [file join $plugin_dir gui main_window.tcl]

    puts "Interactions: All modules loaded"
}

################################################################################
# Main Entry Point
################################################################################

proc ::Interactions::interactions_gui {} {
    variable window

    # Load modules if not already loaded (check for GUI module specifically)
    if {[info commands ::Interactions::GUI::create_main_window] eq ""} {
        load_modules
    }

    # Initialize theme
    ::Interactions::Theme::init

    # Initialize icons
    ::Interactions::Icons::init

    # Check if window already exists
    if {[winfo exists .interactions]} {
        wm deiconify .interactions
        raise .interactions
        return
    }

    # Create main window
    ::Interactions::GUI::create_main_window
}

################################################################################
# Plugin Registration
################################################################################

proc interactions_tk {} {
    ::Interactions::interactions_gui
    return $::Interactions::window
}

# VMD menu registration
#proc ::Interactions::register_menu {} {
#    if {[catch {
#        vmd_install_extension interactions interactions_tk "Analysis/Interactions 2.0"
#    } err]} {
#        puts "Interactions: Could not register with VMD menu: $err"
#        puts "Interactions: Use 'interactions_tk' to launch manually"
#    }
#}

################################################################################
# Utility Functions
################################################################################

proc ::Interactions::get_window {} {
    variable window
    return $window
}

proc ::Interactions::get_paned {} {
    variable paned
    return $paned
}

proc ::Interactions::set_window {w} {
    variable window
    set window $w
}

proc ::Interactions::set_paned {p} {
    variable paned
    set paned $p
}

################################################################################
# Reset Functions
################################################################################

proc ::Interactions::reset_all {} {
    # Clear all data
    ::Interactions::Data::clear all

    # Clear all visualizations by showing placeholders
    catch {::Interactions::Tabs::clear_table}
    catch {::Interactions::Tabs::show_timeline_placeholder}
    catch {::Interactions::Tabs::show_pair_timeline_placeholder}
    catch {::Interactions::Tabs::show_histogram_placeholder}
    catch {::Interactions::Tabs::show_barplot_placeholder}
    catch {::Interactions::Tabs::show_heatmap_placeholder}
    catch {::Interactions::Tabs::show_network_placeholder}
    catch {::Interactions::Tabs::show_chord_placeholder}

    # Update status
    catch {::Interactions::StatusBar::idle "All data cleared"}

    puts "Interactions: All data and visualizations reset"
}

################################################################################
# Startup message
################################################################################
puts "Interactions plugin v$::Interactions::version loaded"
