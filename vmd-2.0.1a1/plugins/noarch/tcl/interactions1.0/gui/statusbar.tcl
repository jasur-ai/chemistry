################################################################################
# Status Bar Module
# Displays current status, interaction counts, and progress
################################################################################

namespace eval ::Interactions::StatusBar {
    variable frame ""
    variable status_label ""
    variable hbond_label ""
    variable salt_label ""
    variable contact_label ""
    variable progress_bar ""

    variable current_status "Ready"
}

################################################################################
# Creation
################################################################################

proc ::Interactions::StatusBar::create {parent} {
    variable frame
    variable status_label
    variable hbond_label
    variable salt_label
    variable contact_label
    variable progress_bar

    set colors_bg [::Interactions::Theme::get_color statusbar_bg]
    set colors_fg [::Interactions::Theme::get_color statusbar_fg]

    set frame [frame $parent.statusbar -bg $colors_bg -height 28]

    # Status message (left side)
    set status_label [label $frame.status -text "Ready" \
        -bg $colors_bg -fg $colors_fg \
        -font BodyFont -anchor w -padx 10]
    pack $status_label -side left -fill y

    # Separator
    frame $frame.sep1 -width 1 -bg "#555555"
    pack $frame.sep1 -side left -fill y -padx 5 -pady 4

    # Interaction counts (center)
    set counts_frame [frame $frame.counts -bg $colors_bg]
    pack $counts_frame -side left -fill y

    # H-bonds count
    set hb_color [::Interactions::Theme::get_interaction_color hbond]
    label $counts_frame.hb_icon -text "\u2022" -fg $hb_color -bg $colors_bg -font BodyFont
    set hbond_label [label $counts_frame.hb_count -text "H-bonds: 0" \
        -bg $colors_bg -fg $colors_fg -font BodyFont]
    pack $counts_frame.hb_icon -side left -padx {10 2}
    pack $hbond_label -side left -padx {0 10}

    # Salt bridges count
    set salt_color [::Interactions::Theme::get_interaction_color salt]
    label $counts_frame.salt_icon -text "\u25C6" -fg $salt_color -bg $colors_bg -font BodyFont
    set salt_label [label $counts_frame.salt_count -text "Salt: 0" \
        -bg $colors_bg -fg $colors_fg -font BodyFont]
    pack $counts_frame.salt_icon -side left -padx {10 2}
    pack $salt_label -side left -padx {0 10}

    # Contacts count
    set contact_color [::Interactions::Theme::get_interaction_color contact]
    label $counts_frame.contact_icon -text "\u25CF" -fg $contact_color -bg $colors_bg -font BodyFont
    set contact_label [label $counts_frame.contact_count -text "Contacts: 0" \
        -bg $colors_bg -fg $colors_fg -font BodyFont]
    pack $counts_frame.contact_icon -side left -padx {10 2}
    pack $contact_label -side left -padx {0 10}

    # Progress bar (right side, hidden by default)
    set progress_bar [ttk::progressbar $frame.progress -mode determinate \
        -length 150 -maximum 100]
    # Don't pack initially - only shown during analysis

    return $frame
}

################################################################################
# Status Updates
################################################################################

proc ::Interactions::StatusBar::set_status {message} {
    variable status_label
    variable current_status

    set current_status $message
    if {$status_label ne "" && [winfo exists $status_label]} {
        $status_label configure -text $message
    }
    update idletasks
}

proc ::Interactions::StatusBar::idle {{message "Ready"}} {
    set_status $message
    hide_progress
}

proc ::Interactions::StatusBar::busy {message} {
    set_status $message
}

proc ::Interactions::StatusBar::error {message} {
    set_status "Error: $message"
}

################################################################################
# Count Updates
################################################################################

proc ::Interactions::StatusBar::update_counts {hbonds salt contacts} {
    variable hbond_label
    variable salt_label
    variable contact_label

    if {$hbond_label ne "" && [winfo exists $hbond_label]} {
        $hbond_label configure -text "H-bonds: $hbonds"
    }
    if {$salt_label ne "" && [winfo exists $salt_label]} {
        $salt_label configure -text "Salt: $salt"
    }
    if {$contact_label ne "" && [winfo exists $contact_label]} {
        $contact_label configure -text "Contacts: $contacts"
    }
    update idletasks
}

proc ::Interactions::StatusBar::clear_counts {} {
    update_counts 0 0 0
}

################################################################################
# Progress Bar
################################################################################

proc ::Interactions::StatusBar::show_progress {} {
    variable progress_bar

    if {$progress_bar ne "" && [winfo exists $progress_bar]} {
        pack $progress_bar -side right -padx 10 -pady 4
        $progress_bar configure -value 0
    }
    update idletasks
}

proc ::Interactions::StatusBar::hide_progress {} {
    variable progress_bar

    if {$progress_bar ne "" && [winfo exists $progress_bar]} {
        pack forget $progress_bar
    }
    update idletasks
}

proc ::Interactions::StatusBar::set_progress {value {max 100}} {
    variable progress_bar

    if {$max <= 0} {
        return
    }

    if {$progress_bar ne "" && [winfo exists $progress_bar]} {
        set percent [expr {100.0 * $value / $max}]
        $progress_bar configure -value $percent
    }
    update idletasks
}

proc ::Interactions::StatusBar::update_progress {current total} {
    if {$total <= 0} {
        return
    }
    set percent [expr {100.0 * $current / $total}]
    set_progress $percent
    set_status "Analyzing frame $current of $total..."
}

puts "Interactions::StatusBar module loaded"
