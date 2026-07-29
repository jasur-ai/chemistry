################################################################################
# Comparison Dialog Module
################################################################################

namespace eval ::RMSDTK::Dialogs {
    proc open_comparison_dialog {} {
        if {![::RMSDTK::Data::exists heatmap_data]} {
            tk_messageBox -title "No Data" \
                -message "Please generate heatmap data first" \
                -type ok -icon warning
            return
        }
        
        set dlg .comparison_dialog
        if {[winfo exists $dlg]} {
            destroy $dlg
        }
        
        toplevel $dlg
        wm title $dlg "Compare Time Windows"
        wm resizable $dlg 0 0
        
        # Instructions
        ttk::label $dlg.info -text "Select two time windows to compare:" \
            -style Header.TLabel
        pack $dlg.info -pady 10
        
        # Window selection
        frame $dlg.select
        pack $dlg.select -padx 20 -pady 10
        
        label $dlg.select.l1 -text "Window 1:"
        ttk::combobox $dlg.select.w1 -state readonly -width 30
        label $dlg.select.l2 -text "Window 2:"
        ttk::combobox $dlg.select.w2 -state readonly -width 30
        
        # Populate
        set windows [::RMSDTK::Data::retrieve heatmap_windows]
        set windowList {}
        for {set i 0} {$i < [llength $windows]} {incr i} {
            lappend windowList "$i: [lindex $windows $i]"
        }
        
        $dlg.select.w1 configure -values $windowList
        $dlg.select.w2 configure -values $windowList
        
        if {[llength $windowList] > 0} {
            $dlg.select.w1 set [lindex $windowList 0]
        }
        if {[llength $windowList] > 1} {
            $dlg.select.w2 set [lindex $windowList end]
        }
        
        grid $dlg.select.l1 -row 0 -column 0 -sticky e -padx 5 -pady 5
        grid $dlg.select.w1 -row 0 -column 1 -padx 5 -pady 5
        grid $dlg.select.l2 -row 1 -column 0 -sticky e -padx 5 -pady 5
        grid $dlg.select.w2 -row 1 -column 1 -padx 5 -pady 5
        
        # Buttons
        frame $dlg.buttons
        pack $dlg.buttons -pady 15
        
        ttk::button $dlg.buttons.compare -text "Compare" -command {
            set w1 [.comparison_dialog.select.w1 get]
            set w2 [.comparison_dialog.select.w2 get]
            if {$w1 ne "" && $w2 ne ""} {
                regexp {^(\d+):} $w1 -> idx1
                regexp {^(\d+):} $w2 -> idx2
                ::RMSDTK::Dialogs::compare_windows $idx1 $idx2
                destroy .comparison_dialog
            }
        }
        
        ttk::button $dlg.buttons.cancel -text "Cancel" \
            -command {destroy .comparison_dialog}
        
        pack $dlg.buttons.compare $dlg.buttons.cancel -side left -padx 10
    }
    
    proc compare_windows {window1 window2} {
        set data [::RMSDTK::Data::retrieve heatmap_data]
        set windows [::RMSDTK::Data::retrieve heatmap_windows]
        
        if {$window1 >= [llength $data] || $window2 >= [llength $data]} {
            puts "Invalid window indices"
            return
        }
        
        # Create comparison window
        set cmpWin .compare_window
        if {[winfo exists $cmpWin]} {
            destroy $cmpWin
        }
        
        toplevel $cmpWin
        wm title $cmpWin "Window Comparison"
        wm geometry $cmpWin 800x500
        
        # Create frames
        set f1 [frame $cmpWin.f1]
        set f2 [frame $cmpWin.f2]
        grid $f1 -row 0 -column 0 -sticky nsew -padx 5 -pady 5
        grid $f2 -row 0 -column 1 -sticky nsew -padx 5 -pady 5
        
        grid rowconfigure $cmpWin 0 -weight 1
        grid columnconfigure $cmpWin 0 -weight 1
        grid columnconfigure $cmpWin 1 -weight 1
        
        # Labels
        ttk::label $f1.label -text "Window $window1: [lindex $windows $window1]" \
            -style Header.TLabel
        ttk::label $f2.label -text "Window $window2: [lindex $windows $window2]" \
            -style Header.TLabel
        pack $f1.label $f2.label -side top -pady 5
        
        # Canvases
        set c1 [canvas $f1.canvas -width 380 -height 300 -bg white]
        set c2 [canvas $f2.canvas -width 380 -height 300 -bg white]
        pack $c1 $c2 -side top -fill both -expand 1
        
        # Draw data
        draw_window_comparison $c1 [lindex $data $window1]
        draw_window_comparison $c2 [lindex $data $window2]
        
        # Calculate correlation
        set data1 [lindex $data $window1]
        set data2 [lindex $data $window2]
        set correlation [::RMSDTK::Math::calculate_correlation $data1 $data2]
        
        # Stats frame
        set statsFrame [frame $cmpWin.stats]
        grid $statsFrame -row 1 -column 0 -columnspan 2 -sticky ew -padx 5 -pady 5
        
        ttk::label $statsFrame.label \
            -text "Correlation coefficient: [format %.4f $correlation]"
        pack $statsFrame.label
        
        # Close button
        ttk::button $cmpWin.close -text "Close" -command {destroy .compare_window}
        grid $cmpWin.close -row 2 -column 0 -columnspan 2 -pady 10
    }
    
    proc draw_window_comparison {canvas windowData} {
        set nResidues [llength $windowData]
        
        set minmax [::RMSDTK::Math::find_min_max $windowData]
        set minVal [lindex $minmax 0]
        set maxVal [lindex $minmax 1]
        set range [expr $maxVal - $minVal]
        
        if {$range == 0} {set range 1}
        
        set barWidth [expr 380.0 / $nResidues]
        set maxHeight 250
        
        for {set r 0} {$r < $nResidues} {incr r} {
            set value [lindex $windowData $r]
            set normalizedValue [expr ($value - $minVal) / $range]
            set barHeight [expr $normalizedValue * $maxHeight]
            
            set x1 [expr $r * $barWidth]
            set x2 [expr $x1 + $barWidth - 1]
            set y1 [expr 280 - $barHeight]
            set y2 280
            
            set color [::RMSDTK::ColorMap::value_to_color $normalizedValue]
            
            $canvas create rectangle $x1 $y1 $x2 $y2 -fill $color -outline ""
        }
        
        # Scale labels
        $canvas create text 10 10 -text [format "Max: %.3f" $maxVal] \
            -anchor nw -font [::RMSDTK::Theme::get_font small]
        $canvas create text 10 270 -text [format "Min: %.3f" $minVal] \
            -anchor sw -font [::RMSDTK::Theme::get_font small]
    }
}
