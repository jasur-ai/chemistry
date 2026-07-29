################################################################################
# Controls Module
# Toolbar buttons and action handlers
################################################################################

namespace eval ::Interactions::Controls {
    variable notebook ""
    variable run_button ""
    variable analysis_running 0
}

################################################################################
# Toolbar Creation
################################################################################

proc ::Interactions::Controls::create_toolbar {parent} {
    variable notebook

    set ribbon_bg [::Interactions::Theme::get_color ribbon_bg]
    set hover_bg [::Interactions::Theme::get_color button_hover]
    set pressed_bg [::Interactions::Theme::get_color button_pressed]
    set accent [::Interactions::Theme::get_color accent]
    set accent_dark [::Interactions::Theme::get_color accent_dark]

    set toolbar [frame $parent.toolbar -bg $ribbon_bg]

    set btn_frame [frame $toolbar.buttons -bg $ribbon_bg]
    pack $btn_frame -side left -fill x -expand 0 -padx 4 -pady 4

    # ===== RUN BUTTON (Primary action) =====
    set run_btn [frame $btn_frame.run -bg $accent -cursor hand2]
    pack $run_btn -side left -padx {0 8}

    label $run_btn.icon -text "\u25B6" -font IconFont -bg $accent -fg white -padx 4
    label $run_btn.text -text "Run" -font BodyFont -bg $accent -fg white -padx 4
    pack $run_btn.icon -side left
    pack $run_btn.text -side left -padx {0 8}

    foreach w [list $run_btn $run_btn.icon $run_btn.text] {
        bind $w <Enter> [list apply {{btn dark} {
            $btn configure -bg $dark
            foreach child [winfo children $btn] { $child configure -bg $dark }
        }} $run_btn $accent_dark]

        bind $w <Leave> [list apply {{btn accent} {
            $btn configure -bg $accent
            foreach child [winfo children $btn] { $child configure -bg $accent }
        }} $run_btn $accent]

        bind $w <Button-1> {::Interactions::Controls::run_analysis}
    }

    # ===== EXPORT MENUBUTTON =====
    set export_btn [frame $btn_frame.export -bg $ribbon_bg -cursor hand2]
    pack $export_btn -side left -padx 4

    label $export_btn.icon -text "\u2913" -font IconFont -bg $ribbon_bg -padx 2
    label $export_btn.text -text "Export \u25BE" -font BodyFont -bg $ribbon_bg -padx 2
    pack $export_btn.icon -side left
    pack $export_btn.text -side left -padx {0 4}

    set export_menu [menu $export_btn.menu -tearoff 0 -font BodyFont]
    $export_menu add command -label "Export Table as CSV" \
        -command {::Interactions::Export::export_table_csv}
    $export_menu add command -label "Export Timeline as CSV" \
        -command {::Interactions::Export::export_timeline_csv}
    $export_menu add separator
    $export_menu add command -label "Export Plot as PNG" \
        -command {::Interactions::Export::export_plot_png}
    $export_menu add command -label "Export Heatmap as PNG" \
        -command {::Interactions::Export::export_heatmap_png}
    $export_menu add separator
    $export_menu add command -label "Export as SVG" \
        -command {::Interactions::Export::export_svg}

    foreach w [list $export_btn $export_btn.icon $export_btn.text] {
        bind $w <Enter> [list apply {{btn hover} {
            $btn configure -bg $hover
            foreach child [winfo children $btn] { $child configure -bg $hover }
        }} $export_btn $hover_bg]

        bind $w <Leave> [list apply {{btn normal} {
            $btn configure -bg $normal
            foreach child [winfo children $btn] { $child configure -bg $normal }
        }} $export_btn $ribbon_bg]

        bind $w <Button-1> [list apply {{menu btn} {
            set x [winfo rootx $btn]
            set y [expr {[winfo rooty $btn] + [winfo height $btn]}]
            tk_popup $menu $x $y
        }} $export_menu $export_btn]
    }

    # ===== RESET MENUBUTTON =====
    set reset_btn [frame $btn_frame.reset -bg $ribbon_bg -cursor hand2]
    pack $reset_btn -side left -padx 4

    label $reset_btn.icon -text "\u21BB" -font IconFont -bg $ribbon_bg -padx 2
    label $reset_btn.text -text "Reset \u25BE" -font BodyFont -bg $ribbon_bg -padx 2
    pack $reset_btn.icon -side left
    pack $reset_btn.text -side left -padx {0 4}

    set reset_menu [menu $reset_btn.menu -tearoff 0 -font BodyFont]
    $reset_menu add command -label "Reset Current Tab" \
        -command {::Interactions::Controls::reset_current_tab}
    $reset_menu add command -label "Reset All" \
        -command {::Interactions::reset_all}

    foreach w [list $reset_btn $reset_btn.icon $reset_btn.text] {
        bind $w <Enter> [list apply {{btn hover} {
            $btn configure -bg $hover
            foreach child [winfo children $btn] { $child configure -bg $hover }
        }} $reset_btn $hover_bg]

        bind $w <Leave> [list apply {{btn normal} {
            $btn configure -bg $normal
            foreach child [winfo children $btn] { $child configure -bg $normal }
        }} $reset_btn $ribbon_bg]

        bind $w <Button-1> [list apply {{menu btn} {
            set x [winfo rootx $btn]
            set y [expr {[winfo rooty $btn] + [winfo height $btn]}]
            tk_popup $menu $x $y
        }} $reset_menu $reset_btn]
    }

    # ===== FILTER MENUBUTTON =====
    set filter_btn [frame $btn_frame.filter -bg $ribbon_bg -cursor hand2]
    pack $filter_btn -side left -padx 4

    label $filter_btn.icon -text "\u2261" -font IconFont -bg $ribbon_bg -padx 2
    label $filter_btn.text -text "Filter \u25BE" -font BodyFont -bg $ribbon_bg -padx 2
    pack $filter_btn.icon -side left
    pack $filter_btn.text -side left -padx {0 4}

    set filter_menu [menu $filter_btn.menu -tearoff 0 -font BodyFont]
    $filter_menu add checkbutton -label "Show H-bonds" \
        -variable ::Interactions::Config::settings(showHbonds) \
        -command {::Interactions::Controls::apply_filter}
    $filter_menu add checkbutton -label "Show Salt bridges" \
        -variable ::Interactions::Config::settings(showSalt) \
        -command {::Interactions::Controls::apply_filter}
    $filter_menu add checkbutton -label "Show Contacts" \
        -variable ::Interactions::Config::settings(showContacts) \
        -command {::Interactions::Controls::apply_filter}
    $filter_menu add separator
    $filter_menu add command -label "Show All" -command {
        ::Interactions::Config::setval showHbonds 1
        ::Interactions::Config::setval showSalt 1
        ::Interactions::Config::setval showContacts 1
        ::Interactions::Controls::apply_filter
    }

    foreach w [list $filter_btn $filter_btn.icon $filter_btn.text] {
        bind $w <Enter> [list apply {{btn hover} {
            $btn configure -bg $hover
            foreach child [winfo children $btn] { $child configure -bg $hover }
        }} $filter_btn $hover_bg]

        bind $w <Leave> [list apply {{btn normal} {
            $btn configure -bg $normal
            foreach child [winfo children $btn] { $child configure -bg $normal }
        }} $filter_btn $ribbon_bg]

        bind $w <Button-1> [list apply {{menu btn} {
            set x [winfo rootx $btn]
            set y [expr {[winfo rooty $btn] + [winfo height $btn]}]
            tk_popup $menu $x $y
        }} $filter_menu $filter_btn]
    }

    # Separator line at bottom
    frame $toolbar.sep -height 1 -bg [::Interactions::Theme::get_color group_border]
    pack $toolbar.sep -side bottom -fill x

    return $toolbar
}

################################################################################
# Filter Bar Creation
################################################################################

proc ::Interactions::Controls::create_filter_bar {parent} {
    set ribbon_bg [::Interactions::Theme::get_color ribbon_bg]
    set group_border [::Interactions::Theme::get_color group_border]

    set filter_bar [frame $parent.filter_bar -bg $ribbon_bg]

    # Left side: Persistence range
    set pers_frame [frame $filter_bar.pers -bg $ribbon_bg]
    pack $pers_frame -side left -padx 8 -pady 4

    label $pers_frame.lbl -text "Persistence:" -font BodyFont -bg $ribbon_bg
    pack $pers_frame.lbl -side left -padx {0 4}

    spinbox $pers_frame.min -from 0.0 -to 100.0 -increment 1.0 -width 5 \
        -textvariable ::Interactions::Config::settings(persistenceMin) \
        -font BodyFont -command {::Interactions::Controls::apply_filter}
    pack $pers_frame.min -side left
    bind $pers_frame.min <Return> {::Interactions::Controls::apply_filter}
    bind $pers_frame.min <FocusOut> {::Interactions::Controls::apply_filter}

    label $pers_frame.dash -text "-" -font BodyFont -bg $ribbon_bg
    pack $pers_frame.dash -side left -padx 4

    spinbox $pers_frame.max -from 0.0 -to 100.0 -increment 1.0 -width 5 \
        -textvariable ::Interactions::Config::settings(persistenceMax) \
        -font BodyFont -command {::Interactions::Controls::apply_filter}
    pack $pers_frame.max -side left
    bind $pers_frame.max <Return> {::Interactions::Controls::apply_filter}
    bind $pers_frame.max <FocusOut> {::Interactions::Controls::apply_filter}

    label $pers_frame.pct -text "%" -font BodyFont -bg $ribbon_bg
    pack $pers_frame.pct -side left -padx {2 0}

    # Separator
    frame $filter_bar.sep1 -width 1 -bg $group_border
    pack $filter_bar.sep1 -side left -fill y -padx 8 -pady 4

    # Middle: Type toggles
    set type_frame [frame $filter_bar.types -bg $ribbon_bg]
    pack $type_frame -side left -padx 4 -pady 4

    label $type_frame.lbl -text "Show:" -font BodyFont -bg $ribbon_bg
    pack $type_frame.lbl -side left -padx {0 4}

    checkbutton $type_frame.hb -text "H-bonds" -font BodyFont -bg $ribbon_bg \
        -variable ::Interactions::Config::settings(showHbonds) \
        -command {::Interactions::Controls::apply_filter}
    pack $type_frame.hb -side left -padx 2

    checkbutton $type_frame.salt -text "Salt" -font BodyFont -bg $ribbon_bg \
        -variable ::Interactions::Config::settings(showSalt) \
        -command {::Interactions::Controls::apply_filter}
    pack $type_frame.salt -side left -padx 2

    checkbutton $type_frame.cont -text "Contacts" -font BodyFont -bg $ribbon_bg \
        -variable ::Interactions::Config::settings(showContacts) \
        -command {::Interactions::Controls::apply_filter}
    pack $type_frame.cont -side left -padx 2

    # All button
    button $type_frame.all -text "All" -font BodyFont -padx 6 -pady 1 \
        -command {
            ::Interactions::Config::setval showHbonds 1
            ::Interactions::Config::setval showSalt 1
            ::Interactions::Config::setval showContacts 1
            ::Interactions::Config::setval persistenceMin 0.0
            ::Interactions::Config::setval persistenceMax 100.0
            ::Interactions::Controls::apply_filter
        }
    pack $type_frame.all -side left -padx {8 0}

    # Separator line at bottom
    frame $filter_bar.sep_bottom -height 1 -bg $group_border
    pack $filter_bar.sep_bottom -side bottom -fill x

    return $filter_bar
}

################################################################################
# Notebook Management
################################################################################

proc ::Interactions::Controls::set_notebook {nb} {
    variable notebook
    set notebook $nb
}

proc ::Interactions::Controls::get_active_tab {} {
    variable notebook

    if {$notebook eq "" || ![winfo exists $notebook]} {
        return ""
    }

    set currentTab [$notebook select]

    foreach tab {table timeline pair_timeline histogram barplot heatmap network chord} {
        if {[string match "*.$tab" $currentTab]} {
            return $tab
        }
    }

    return ""
}

################################################################################
# Action Handlers
################################################################################

proc ::Interactions::Controls::run_analysis {} {
    variable analysis_running

    # Prevent concurrent analyses
    if {$analysis_running} {
        ::Interactions::StatusBar::set_status "Analysis already in progress..."
        return
    }

    # Validate before running
    if {![::Interactions::Validation::validate_before_analysis]} {
        return
    }

    set analysis_running 1

    set molid [::Interactions::Input::get_selected_molid]
    set mode [::Interactions::Config::get analysisMode]

    ::Interactions::StatusBar::busy "Starting analysis..."
    ::Interactions::StatusBar::show_progress

    try {
        if {$mode eq "current"} {
            # Single frame analysis
            set frame [molinfo $molid get frame]
            set results [::Interactions::Analysis::analyze_single_frame $molid $frame]

            # Store results
            ::Interactions::Data::store interactions [dict get $results all_interactions]
            ::Interactions::Data::store hbonds [dict get $results hbonds]
            ::Interactions::Data::store saltbridges [dict get $results saltbridges]
            ::Interactions::Data::store contacts [dict get $results contacts]

            # Update counts
            set hb_count [llength [dict get $results hbonds]]
            set salt_count [llength [dict get $results saltbridges]]
            set contact_count [llength [dict get $results contacts]]

        } else {
            # Trajectory analysis with progress callback
            set results [::Interactions::Analysis::analyze_trajectory $molid \
                [list ::Interactions::StatusBar::update_progress]]

            # Store all results
            ::Interactions::Data::store interactions [dict get $results interactions]
            ::Interactions::Data::store hbonds [dict get $results hbonds]
            ::Interactions::Data::store saltbridges [dict get $results saltbridges]
            ::Interactions::Data::store contacts [dict get $results contacts]
            ::Interactions::Data::store timeline_hbonds [dict get $results timeline_hbonds]
            ::Interactions::Data::store timeline_salt [dict get $results timeline_salt]
            ::Interactions::Data::store timeline_contacts [dict get $results timeline_contacts]
            ::Interactions::Data::store frame_pairs_hbonds [dict get $results frame_pairs_hbonds]
            ::Interactions::Data::store frame_pairs_salt [dict get $results frame_pairs_salt]
            ::Interactions::Data::store frame_pairs_contacts [dict get $results frame_pairs_contacts]
            ::Interactions::Data::store heatmap_data [dict get $results heatmap_data]
            ::Interactions::Data::store residues_a [dict get $results residues_a]
            ::Interactions::Data::store residues_b [dict get $results residues_b]
            ::Interactions::Data::store resinfo_a [dict get $results resinfo_a]
            ::Interactions::Data::store resinfo_b [dict get $results resinfo_b]
            ::Interactions::Data::store frame_start [dict get $results frame_start]
            ::Interactions::Data::store frame_end [dict get $results frame_end]
            ::Interactions::Data::store statistics [dict get $results statistics]

            # Cache for multi-molecule support
            ::Interactions::Data::cache_results $molid $results

            set hb_count [llength [dict get $results hbonds]]
            set salt_count [llength [dict get $results saltbridges]]
            set contact_count [llength [dict get $results contacts]]
        }

        # Update UI
        ::Interactions::StatusBar::update_counts $hb_count $salt_count $contact_count

        # Refresh visualizations
        catch {::Interactions::Tabs::refresh_table}
        catch {::Interactions::Plots::update_timeline}
        catch {::Interactions::Tabs::draw_pair_timeline}
        catch {::Interactions::Tabs::update_histogram}
        catch {::Interactions::Tabs::update_barplot}
        catch {::Interactions::Heatmap::draw}
        catch {::Interactions::Tabs::draw_network}
        catch {::Interactions::Tabs::draw_chord}

        # Mark config as calculated
        ::Interactions::Config::mark_config_calculated interactions

        set total [expr {$hb_count + $salt_count + $contact_count}]
        ::Interactions::StatusBar::idle "Analysis complete: $total interactions found"

    } on error {err} {
        ::Interactions::StatusBar::error $err
        puts "Analysis error: $err"
    } finally {
        set analysis_running 0
        ::Interactions::StatusBar::hide_progress
    }
}

proc ::Interactions::Controls::reset_current_tab {} {
    set tab [get_active_tab]

    switch $tab {
        "table" {
            catch {::Interactions::Tabs::clear_table}
        }
        "timeline" {
            catch {::Interactions::Plots::clear_all}
        }
        "pair_timeline" {
            catch {::Interactions::Tabs::clear_pair_timeline}
        }
        "histogram" {
            catch {::Interactions::Tabs::clear_histogram}
        }
        "barplot" {
            catch {::Interactions::Tabs::clear_barplot}
        }
        "heatmap" {
            catch {::Interactions::Heatmap::clear_all}
        }
        "network" {
            catch {::Interactions::Tabs::clear_network}
        }
        "chord" {
            catch {::Interactions::Tabs::clear_chord}
        }
    }

    ::Interactions::StatusBar::idle "Tab reset"
}

proc ::Interactions::Controls::apply_filter {} {
    # Refresh all views with current filter settings
    catch {::Interactions::Tabs::refresh_table}
    catch {::Interactions::Tabs::draw_timeline_plot}
    catch {::Interactions::Tabs::refresh_pair_timeline}
    catch {::Interactions::Tabs::draw_histogram}
    catch {::Interactions::Tabs::draw_barplot}
    catch {::Interactions::Tabs::draw_heatmap}
    catch {::Interactions::Tabs::draw_network}
    catch {::Interactions::Tabs::draw_chord}
}

puts "Interactions::Controls module loaded"
