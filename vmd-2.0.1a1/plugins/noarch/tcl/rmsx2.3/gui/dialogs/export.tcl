################################################################################
# Export Dialog Module
################################################################################

namespace eval ::RMSDTK::Dialogs {
    proc open_export_dialog {} {
        if {![::RMSDTK::Data::exists heatmap_data]} {
            tk_messageBox -title "Export Error" \
                -message "No heatmap data to export" \
                -type ok -icon error
            return
        }
        
        set dlg .export_dialog
        if {[winfo exists $dlg]} {
            destroy $dlg
        }
        
        toplevel $dlg
        wm title $dlg "Export Heatmap"
        wm resizable $dlg 0 0
        
        ttk::label $dlg.label -text "Choose export format:" \
            -style Header.TLabel
        pack $dlg.label -pady 10
        
        frame $dlg.buttons
        pack $dlg.buttons -pady 10
        
        ttk::button $dlg.buttons.png -text "PNG Heatmap" -command {
            ::RMSDTK::Export::handle_export heatmap png
            destroy .export_dialog
        }
        
        ttk::button $dlg.buttons.ps -text "PostScript" -command {
            set filename [tk_getSaveFile -defaultextension ".ps" \
                -filetypes {{"PostScript" ".ps"} {"All Files" "*"}}]
            if {$filename ne ""} {
                ::RMSDTK::Export::PostScript::export_canvas \
                    [::RMSDTK::Heatmap::canvas] $filename
                destroy .export_dialog
            }
        }
        
        ttk::button $dlg.buttons.csv -text "CSV Data" -command {
            ::RMSDTK::Export::handle_export heatmap csv
            destroy .export_dialog
        }
        
        ttk::button $dlg.buttons.cancel -text "Cancel" \
            -command {destroy .export_dialog}
        
        grid $dlg.buttons.png -row 0 -column 0 -padx 5 -pady 5 -sticky ew
        grid $dlg.buttons.ps -row 0 -column 1 -padx 5 -pady 5 -sticky ew
        grid $dlg.buttons.csv -row 1 -column 0 -padx 5 -pady 5 -sticky ew
        grid $dlg.buttons.cancel -row 1 -column 1 -padx 5 -pady 5 -sticky ew
        
        grid columnconfigure $dlg.buttons 0 -weight 1
        grid columnconfigure $dlg.buttons 1 -weight 1
    }
}
