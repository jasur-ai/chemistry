################################################################################
# RMSF Tab Module
################################################################################
namespace eval ::RMSDTK::Tabs {
    proc create_rmsf_tab {notebook} {
        set tab [ttk::frame $notebook.rmsf -padding 0]
        $notebook add $tab -text "RMSF"

        grid rowconfigure $tab 0 -weight 1
        grid columnconfigure $tab 0 -weight 1

        # Create plot - create_plot handles placeholder and layout
        set plot [::RMSDTK::Plots::create_plot rmsf $tab \
            "RMSF Plot" "Residue" "RMSF (Å)"]

        # Note: create_plot now handles grid layout with placeholder support
        # The placeholder is shown initially; plot is revealed when data is available

        return $tab
    }
}
