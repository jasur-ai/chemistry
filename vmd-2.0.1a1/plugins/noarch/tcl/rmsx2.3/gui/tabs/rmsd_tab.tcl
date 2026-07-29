################################################################################
# RMSD Tab Module
################################################################################
namespace eval ::RMSDTK::Tabs {
    proc create_rmsd_tab {notebook} {
        set tab [ttk::frame $notebook.rmsd -padding 0]
        $notebook add $tab -text "RMSD"

        grid rowconfigure $tab 0 -weight 1
        grid columnconfigure $tab 0 -weight 1

        # Create plot - create_plot handles placeholder and layout
        set plot [::RMSDTK::Plots::create_plot rmsd $tab \
            "RMSD Plot" "Frame" "RMSD (Å)"]

        return $tab
    }
}


################################################################################
# Main GUI Setup Helper
################################################################################
namespace eval ::RMSDTK::Tabs {
    # Helper function to initialize all tabs and connect controls
    proc initialize_tabs {notebook} {
        # Create all plot tabs
        create_rmsd_tab $notebook
        create_rmsf_tab $notebook
        create_wrmsd_tab $notebook
        create_heatmap_autofit_tab $notebook

        # Register the notebook with the Controls module
        ::RMSDTK::Controls::set_notebook $notebook

        # Note: Tab change binding is set in main_window.tcl - do not duplicate here
    }
}
