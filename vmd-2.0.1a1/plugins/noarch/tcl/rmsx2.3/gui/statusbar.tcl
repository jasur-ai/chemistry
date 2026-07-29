################################################################################
# Status Bar Module - Modern Dark Theme (Simplified)
################################################################################
namespace eval ::RMSDTK::StatusBar {
    variable statusLabel ""
    variable statusFrame ""
    variable semaphoreState "idle"  ;# idle, running, error, warning
    variable statusIndicator ""     ;# Status dot indicator

    # Create the status bar frame and widgets
    proc create {parent} {
        variable statusFrame

        # Status bar frame with dark background
        set statusFrame [frame $parent.statusbar -bg [::RMSDTK::Theme::get_color statusbar_bg]]

        # Create status bar content
        create_widgets $statusFrame

        # Set initial status
        set_status "Ready"
        set_semaphore "idle"

        return $statusFrame
    }

    # Create the status bar widgets
    proc create_widgets {parent} {
        variable statusLabel
        variable statusIndicator

        set bg_color [::RMSDTK::Theme::get_color statusbar_bg]
        set fg_color [::RMSDTK::Theme::get_color statusbar_fg]
        set secondary_color [::RMSDTK::Theme::get_color statusbar_secondary]

        # Create separator line above status bar
        frame $parent.sep -height 1 -bg [::RMSDTK::Theme::get_color group_border]
        grid $parent.sep -row 0 -column 0 -columnspan 3 -sticky ew

        # Status indicator dot (left) - single colored dot using scaled size
        set indicator_size [::RMSDTK::Theme::get_indicator_size]
        set statusIndicator [canvas $parent.indicator -width $indicator_size -height $indicator_size \
            -highlightthickness 0 -bg $bg_color]
        grid $statusIndicator -row 1 -column 0 -sticky w -padx {8 4} -pady 4

        # Status message label (expanding)
        set statusLabel [label $parent.status -text "Ready" -anchor w \
            -bg $bg_color -fg $fg_color -font BodyFont]
        grid $statusLabel -row 1 -column 1 -sticky ew -padx {4 8} -pady 4

        # Secondary info label (right side)
        label $parent.secondary -text "" -anchor e \
            -bg $bg_color -fg $secondary_color -font SmallFont
        grid $parent.secondary -row 1 -column 2 -sticky e -padx {8 12} -pady 4

        # Configure column weights
        grid columnconfigure $parent 0 -weight 0  ;# Indicator - fixed size
        grid columnconfigure $parent 1 -weight 1  ;# Message - expand
        grid columnconfigure $parent 2 -weight 0  ;# Secondary - fixed

        # Initialize indicator
        draw_status_indicator "idle"
    }

    # Draw status indicator (single dot with state color)
    proc draw_status_indicator {state} {
        variable statusIndicator
        variable semaphoreState

        if {![winfo exists $statusIndicator]} return

        set semaphoreState $state

        # Clear canvas
        $statusIndicator delete all

        # Determine indicator color based on state
        switch -- $state {
            "idle" {
                set color [::RMSDTK::Theme::get_color success]
            }
            "running" {
                set color [::RMSDTK::Theme::get_color warning]
            }
            "error" {
                set color [::RMSDTK::Theme::get_color error]
            }
            "warning" {
                set color [::RMSDTK::Theme::get_color warning]
            }
            default {
                set color [::RMSDTK::Theme::get_color disabledFg]
            }
        }

        # Get scaled indicator size
        set size [::RMSDTK::Theme::get_indicator_size]
        set outer_margin 2
        set inner_margin 4

        # Scale margins proportionally
        set scale_factor [::RMSDTK::Theme::get_scale_factor]
        set outer_margin [expr {int(2 * $scale_factor)}]
        set inner_margin [expr {int(4 * $scale_factor)}]

        # Draw the indicator dot with a subtle glow effect
        set outer_end [expr {$size - $outer_margin}]
        set inner_end [expr {$size - $inner_margin}]

        # Outer glow (subtle)
        $statusIndicator create oval $outer_margin $outer_margin $outer_end $outer_end \
            -fill $color -outline "" -tags glow

        # Inner bright dot
        $statusIndicator create oval $inner_margin $inner_margin $inner_end $inner_end \
            -fill $color -outline "#ffffff" -width 1
    }

    # Legacy semaphore drawing (for compatibility)
    proc draw_semaphore {state} {
        draw_status_indicator $state
    }

    # Set status message
    proc set_status {message} {
        variable statusLabel

        if {![winfo exists $statusLabel]} return

        $statusLabel configure -text $message
        update idletasks
    }

    # Set secondary info text
    proc set_secondary {text} {
        variable statusFrame

        if {![winfo exists $statusFrame]} return

        set secondary_label $statusFrame.secondary
        if {[winfo exists $secondary_label]} {
            $secondary_label configure -text $text
        }
        update idletasks
    }

    # Set semaphore state
    proc set_semaphore {state} {
        draw_status_indicator $state
    }

    # Reset status bar to initial state
    proc reset {} {
        set_status "Ready"
        set_semaphore "idle"
        set_secondary ""
    }

    # Convenience functions for common states
    proc idle {message} {
        set_status $message
        set_semaphore "idle"
    }

    proc running {message} {
        set_status $message
        set_semaphore "running"
    }

    proc error {message} {
        set_status $message
        set_semaphore "error"
    }

    proc warning {message} {
        set_status $message
        set_semaphore "warning"
    }

    proc success {message} {
        set_status $message
        set_semaphore "idle"
    }

    # Get current state
    proc get_state {} {
        variable semaphoreState
        return $semaphoreState
    }

    # Refresh indicator size after scale change (called from Theme::refresh_ui_scale)
    proc refresh_indicator {} {
        variable statusIndicator
        variable semaphoreState

        if {![winfo exists $statusIndicator]} return

        # Get new scaled size
        set size [::RMSDTK::Theme::get_indicator_size]

        # Resize canvas
        $statusIndicator configure -width $size -height $size

        # Redraw with current state
        draw_status_indicator $semaphoreState
    }

    # Destroy/cleanup the status bar
    proc destroy {} {
        variable statusFrame
        variable statusLabel
        variable statusIndicator

        # Destroy the main frame (this will destroy all child widgets)
        if {[winfo exists $statusFrame]} {
            ::destroy $statusFrame
        }

        # Reset variables
        set statusFrame ""
        set statusLabel ""
        set statusIndicator ""
        set semaphoreState "idle"
    }

    # Check if status bar exists
    proc exists {} {
        variable statusFrame
        return [winfo exists $statusFrame]
    }
}
