################################################################################
# Tooltip Management Module
################################################################################

namespace eval ::RMSDTK::Tooltip {
    variable current_tooltip ""
    
    proc show {x y text} {
        variable current_tooltip
        
        hide
        
        set current_tooltip .rmsx_tooltip
        toplevel $current_tooltip
        wm overrideredirect $current_tooltip 1
        wm geometry $current_tooltip "+[expr $x+10]+[expr $y+10]"
        
        label $current_tooltip.label -text $text -bg lightyellow \
            -relief solid -borderwidth 1 -font [::RMSDTK::Theme::get_font small]
        pack $current_tooltip.label
    }
    
    proc hide {} {
        variable current_tooltip
        if {$current_tooltip ne "" && [winfo exists $current_tooltip]} {
            destroy $current_tooltip
            set current_tooltip ""
        }
    }
}
