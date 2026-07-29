################################################################################
# Statistics Dialog Module
################################################################################

namespace eval ::RMSDTK::Dialogs {
    proc show_heatmap_stats {} {
        if {![::RMSDTK::Data::exists heatmap_data]} {
            tk_messageBox -title "No Data" \
                -message "No heatmap data available for statistics" \
                -type ok -icon warning
            return
        }
        
        set stats [::RMSDTK::Data::get_statistics heatmap_data]
        
        set dlg .stats_dialog
        if {[winfo exists $dlg]} {
            destroy $dlg
        }
        
        toplevel $dlg
        wm title $dlg "Heatmap Statistics"
        wm resizable $dlg 0 0
        
        text $dlg.text -width 50 -height 20 -wrap none
        pack $dlg.text -padx 10 -pady 10
        
        $dlg.text insert end "RMSX Heatmap Statistics\n" title
        $dlg.text insert end "========================\n\n"
        
        $dlg.text insert end "Data Points: [dict get $stats count]\n"
        $dlg.text insert end "Min RMSF: [format %.4f [dict get $stats min]] Å\n"
        $dlg.text insert end "Max RMSF: [format %.4f [dict get $stats max]] Å\n"
        $dlg.text insert end "Mean RMSF: [format %.4f [dict get $stats mean]] Å\n"
        $dlg.text insert end "Median RMSF: [format %.4f [dict get $stats median]] Å\n"
        $dlg.text insert end "Std Dev: [format %.4f [dict get $stats stddev]] Å\n"
        
        $dlg.text configure -state disabled
        
        ttk::button $dlg.close -text "Close" -command {destroy .stats_dialog}
        pack $dlg.close -pady 10
    }
}
