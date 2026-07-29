################################################################################
# Control Buttons Module - Modern Toolbar with Hover Effects
################################################################################
namespace eval ::RMSDTK::Controls {
    variable notebook ""
    variable run_button ""
    variable reset_button ""

    # Track if we've already alerted user about config change for each tab
    variable alerted_for_config
    array set alerted_for_config {
        rmsd ""
        rmsf ""
        wrmsd ""
        heatmap ""
    }

    # Store colormap swatch images (prevent garbage collection)
    variable colormap_swatches
    array set colormap_swatches {}

    # Create a gradient swatch image for a colormap
    proc create_colormap_swatch {scheme {width 24} {height 12}} {
        variable colormap_swatches

        # Return cached image if already created
        if {[info exists colormap_swatches($scheme)] && $colormap_swatches($scheme) ne ""} {
            if {[lsearch -exact [image names] $colormap_swatches($scheme)] >= 0} {
                return $colormap_swatches($scheme)
            }
        }

        # Create new photo image
        set img [image create photo "colormap_swatch_$scheme" -width $width -height $height]

        # Fill with gradient
        for {set x 0} {$x < $width} {incr x} {
            set normalized [expr {double($x) / ($width - 1)}]
            set color [::RMSDTK::ColorMap::value_to_color $normalized $scheme]

            # Draw vertical line at this x position
            for {set y 0} {$y < $height} {incr y} {
                $img put $color -to $x $y
            }
        }

        # Add a subtle border
        set border_color "#888888"
        # Top and bottom borders
        for {set x 0} {$x < $width} {incr x} {
            $img put $border_color -to $x 0
            $img put $border_color -to $x [expr {$height - 1}]
        }
        # Left and right borders
        for {set y 0} {$y < $height} {incr y} {
            $img put $border_color -to 0 $y
            $img put $border_color -to [expr {$width - 1}] $y
        }

        set colormap_swatches($scheme) $img
        return $img
    }

    # Create all colormap swatches
    proc init_colormap_swatches {} {
        foreach scheme {rainbow viridis heat cool grayscale} {
            create_colormap_swatch $scheme
        }
    }

    # Store reference to the notebook widget
    proc set_notebook {notebookWidget} {
        variable notebook
        set notebook $notebookWidget
    }

    # Get the current active tab type
    proc get_active_tab {} {
        variable notebook

        if {$notebook eq "" || ![winfo exists $notebook]} {
            return ""
        }

        # Get current tab
        set currentTab [$notebook select]

        # Extract tab name from widget path
        if {[string match "*.rmsd" $currentTab]} {
            return "rmsd"
        } elseif {[string match "*.rmsf" $currentTab]} {
            return "rmsf"
        } elseif {[string match "*.wrmsd" $currentTab]} {
            return "wrmsd"
        } elseif {[string match "*.heatmap_autofit" $currentTab]} {
            return "heatmap"
        }

        return ""
    }

    # Handle export based on current tab
    proc export_current_tab {format} {
        set tabType [get_active_tab]

        if {$tabType eq ""} {
            puts "Error: No active tab detected"
            return
        }

        puts "Exporting $tabType as $format"

        # Call appropriate export function based on tab
        # Map tab variants to export type
        set exportType $tabType
        ::RMSDTK::Export::handle_export $tabType $format
    }

    # Run analysis for current active tab (smart detection of single vs multi-molecule)
    proc run_current_tab {} {
        variable alerted_for_config

        # Flush any uncommitted entry values (window, ref frame, selections)
        # before reading config for the analysis run.
        ::RMSDTK::Input::commit_pending_changes

        set tabType [get_active_tab]

        if {$tabType eq ""} {
            puts "Error: No active tab detected"
            return
        }

        set analysis_type $tabType

        # Check how many molecules are selected
        set selected_count [::RMSDTK::MoleculeTable::get_selected_count]

        if {$selected_count == 0} {
            tk_messageBox -icon warning -title "No Selection" \
                -message "Please select at least one molecule from the table."
            return
        }

        # Determine if we should use multi-molecule mode
        set use_multi [expr {$selected_count > 1}]

        puts "Running $analysis_type analysis for $selected_count molecule(s)"

        # For multi-molecule mode, validate selections first
        if {$use_multi} {
            if {![::RMSDTK::MultiAnalysis::validate_selection]} {
                tk_messageBox -icon error -title "Validation Error" \
                    -message "Some selected molecules have invalid atom selections. Check the console for details."
                return
            }
        }

        # Validate atom selection matching when fitting to a different molecule
        # This catches mutations, insertions/deletions that would cause fitting to fail
        if {![::RMSDTK::Validation::validate_before_analysis]} {
            return
        }

        # Get the first selected molecule (used for single-molecule mode)
        set selected_mols [::RMSDTK::MoleculeTable::get_selected_molecules]
        set first_mol [lindex $selected_mols 0]

        # Run analysis based on type and mode
        switch $analysis_type {
            "rmsd" {
                if {$use_multi} {
                    ::RMSDTK::MultiAnalysis::calculate_multi_rmsd
                    ::RMSDTK::Plots::update_multi_rmsd
                } else {
                    # Set selected molecule as top for single-molecule analysis
                    mol top $first_mol
                    ::RMSDTK::Plots::update_rmsd
                }
                ::RMSDTK::Config::mark_config_calculated rmsd
            }
            "rmsf" {
                if {$use_multi} {
                    ::RMSDTK::MultiAnalysis::calculate_multi_rmsf
                    ::RMSDTK::Plots::update_multi_rmsf
                } else {
                    mol top $first_mol
                    ::RMSDTK::Plots::update_rmsf
                }
                ::RMSDTK::Config::mark_config_calculated rmsf
            }
            "wrmsd" {
                if {$use_multi} {
                    # Multi-molecule wRMSD: run for all selected molecules and cache results
                    run_wrmsd_multi_molecule $selected_mols
                } else {
                    mol top $first_mol
                    ::RMSDTK::Plots::update_wrmsd
                }
                ::RMSDTK::Config::mark_config_calculated wrmsd
            }
            "heatmap" {
                if {$use_multi} {
                    # Multi-molecule Heatmap: run for all selected molecules and cache results
                    run_heatmap_multi_molecule $selected_mols
                } else {
                    mol top $first_mol
                    ::RMSDTK::Analysis::calculate_heatmap
                    ::RMSDTK::Heatmap::draw_autofit
                }
                ::RMSDTK::Config::mark_config_calculated heatmap
            }
            default {
                puts "Unknown analysis type: $analysis_type"
            }
        }

        # Clear alert flag since we just ran the analysis
        set alerted_for_config($analysis_type) ""
    }

    # Run wRMSD analysis for multiple molecules with caching
    proc run_wrmsd_multi_molecule {mol_list} {
        puts "Running wRMSD for [llength $mol_list] molecules..."

        # Clear previous cache
        ::RMSDTK::Data::clear_wrmsd_cache all

        foreach molid $mol_list {
            puts "  Processing molecule $molid..."
            ::RMSDTK::MoleculeTable::set_status $molid "running"
            update idletasks

            if {[catch {
                # Run analysis for this molecule
                set result [::RMSDTK::Analysis::calculate_wrmsd_for_mol $molid]

                # Cache the results
                ::RMSDTK::Data::cache_wrmsd $molid \
                    [dict get $result data] \
                    [dict get $result windows] \
                    [dict get $result residues] \
                    [dict get $result resinfo]

                ::RMSDTK::MoleculeTable::set_status $molid "computed"
            } err]} {
                puts "  Error analyzing molecule $molid: $err"
                ::RMSDTK::MoleculeTable::set_status $molid "error"
            }
        }

        # Load first molecule's results for display
        set first_mol [lindex $mol_list 0]
        if {[::RMSDTK::Data::load_wrmsd_from_cache $first_mol]} {
            ::RMSDTK::Plots::display_wrmsd
            # Update the molecule selector in wRMSD tab
            ::RMSDTK::Tabs::update_wrmsd_mol_selector $mol_list $first_mol
        }

        puts "Multi-molecule wRMSD complete. Results cached for [llength $mol_list] molecules."
    }

    # Run Heatmap analysis for multiple molecules with caching
    proc run_heatmap_multi_molecule {mol_list} {
        puts "Running Heatmap for [llength $mol_list] molecules..."

        # Clear previous cache
        ::RMSDTK::Data::clear_heatmap_cache all

        foreach molid $mol_list {
            puts "  Processing molecule $molid..."
            ::RMSDTK::MoleculeTable::set_status $molid "running"
            update idletasks

            if {[catch {
                # Run analysis for this molecule
                set result [::RMSDTK::Analysis::calculate_heatmap_for_mol $molid]

                # Cache the results
                ::RMSDTK::Data::cache_heatmap $molid \
                    [dict get $result data] \
                    [dict get $result windows] \
                    [dict get $result residues] \
                    [dict get $result resinfo]

                ::RMSDTK::MoleculeTable::set_status $molid "computed"
            } err]} {
                puts "  Error analyzing molecule $molid: $err"
                ::RMSDTK::MoleculeTable::set_status $molid "error"
            }
        }

        # Load first molecule's results for display
        set first_mol [lindex $mol_list 0]
        if {[::RMSDTK::Data::load_heatmap_from_cache $first_mol]} {
            ::RMSDTK::Heatmap::draw_autofit
            # Update the molecule selector in Heatmap tab
            ::RMSDTK::Tabs::update_heatmap_mol_selector $mol_list $first_mol
        }

        puts "Multi-molecule Heatmap complete. Results cached for [llength $mol_list] molecules."
    }

    # Reset current tab only
    proc reset_current_tab {} {
        variable alerted_for_config

        set tabType [get_active_tab]

        if {$tabType eq ""} {
            puts "Error: No active tab detected"
            return
        }

        puts "Resetting tab: $tabType"

        set analysis_type $tabType

        # Clear data and plots for current tab
        switch $analysis_type {
            "rmsd" {
                ::RMSDTK::Plots::clear_plot rmsd
                ::RMSDTK::Data::clear rmsd
                ::RMSDTK::Config::clear_config_cache rmsd
            }
            "rmsf" {
                ::RMSDTK::Plots::clear_plot rmsf
                ::RMSDTK::Data::clear rmsf
                ::RMSDTK::Config::clear_config_cache rmsf
            }
            "wrmsd" {
                ::RMSDTK::Plots::clear_plot wrmsd
                ::RMSDTK::Data::clear wrmsd
                ::RMSDTK::Data::clear wrmsd_windows
                ::RMSDTK::Data::clear_wrmsd_cache all
                ::RMSDTK::Tabs::hide_wrmsd_mol_selector
                ::RMSDTK::Config::clear_config_cache wrmsd
            }
            "heatmap" {
                ::RMSDTK::Heatmap::clear_all
                ::RMSDTK::Data::clear heatmap_data
                ::RMSDTK::Data::clear heatmap_windows
                ::RMSDTK::Data::clear_heatmap_cache all
                ::RMSDTK::Tabs::hide_heatmap_mol_selector
                ::RMSDTK::Config::clear_config_cache heatmap
            }
            default {
                puts "Unknown tab type: $analysis_type"
            }
        }

        # Clear alert flag since we just reset the tab
        set alerted_for_config($analysis_type) ""

        puts "$analysis_type has been reset."
    }

    # Show dialog asking if user wants to rerun analysis due to config change
    proc show_config_change_dialog {analysis_type} {
        set w [::RMSDTK::GUI::get_window]

        set response [tk_messageBox -parent $w \
            -icon question \
            -type yesno \
            -title "Configuration Changed" \
            -message "The configuration has changed since the last $analysis_type calculation.\n\nDo you want to rerun the analysis with the new settings?"]

        return $response
    }

    # Clear all alert flags (useful when resetting all)
    proc clear_all_alerts {} {
        variable alerted_for_config
        array set alerted_for_config {
            rmsd ""
            rmsf ""
            wrmsd ""
            heatmap ""
        }
    }

    # Update button states when tab changes
    # Optimized: Uses cached fingerprint check to avoid duplicate computation
    proc on_tab_changed {} {
        variable alerted_for_config

        set tabType [get_active_tab]
        set analysis_type $tabType

        # Update Window field state based on active tab
        ::RMSDTK::Input::update_window_state $analysis_type

        # Check if config has changed for this tab
        if {$analysis_type ne ""} {
            set data_key $analysis_type
            if {$analysis_type eq "heatmap"} {
                set data_key "heatmap_data"
            }

            # Early exit if no data exists - skip fingerprint computation entirely
            if {![::RMSDTK::Data::exists $data_key]} {
                return
            }

            # Get fingerprint once and check if changed (optimized version returns both)
            lassign [::RMSDTK::Config::check_config_changed $analysis_type] config_changed current_config_fp

            # Only alert if:
            # 1. Config has changed (data existence already checked above)
            # 2. We haven't already alerted for this exact config change
            if {$config_changed && $alerted_for_config($analysis_type) ne $current_config_fp} {
                # Show alert dialog
                set response [show_config_change_dialog $analysis_type]

                # Mark that we've alerted for this config
                set alerted_for_config($analysis_type) $current_config_fp

                # If user chooses Yes, rerun the analysis
                if {$response eq "yes"} {
                    run_current_tab
                }
            }
        }
    }

    # Create modern toolbar with ribbon-style background
    proc create_toolbar {parent} {
        # Toolbar frame with ribbon background color
        set toolbar [frame $parent.toolbar -bg [::RMSDTK::Theme::get_color ribbon_bg]]

        # Inner frame for button layout
        set btn_frame [frame $toolbar.buttons -bg [::RMSDTK::Theme::get_color ribbon_bg]]
        pack $btn_frame -side left -fill x -expand 0 -padx 4 -pady 4

        # Get colors for hover effects
        set normal_bg [::RMSDTK::Theme::get_color ribbon_bg]
        set hover_bg [::RMSDTK::Theme::get_color button_hover]
        set pressed_bg [::RMSDTK::Theme::get_color button_pressed]
        set accent [::RMSDTK::Theme::get_color accent]

        # Initialize icons
        ::RMSDTK::Icons::init

        # ===== RUN BUTTON (Primary action - accent colored) =====
        set run_btn [frame $btn_frame.run -bg $accent -cursor hand2]
        pack $run_btn -side left -padx {0 8}

        # Use play icon if available, fallback to text
        if {[::RMSDTK::Icons::exists play]} {
            label $run_btn.icon -image [::RMSDTK::Icons::get play medium] \
                -bg $accent -padx 4
        } else {
            label $run_btn.icon -text "\u25B6" -font IconFont \
                -bg $accent -fg white -padx 4
        }
        label $run_btn.text -text "Run" -font BodyFont \
            -bg $accent -fg white -padx 4
        pack $run_btn.icon -side left
        pack $run_btn.text -side left -padx {0 8}

        # Bind hover and click events for Run button
        foreach w [list $run_btn $run_btn.icon $run_btn.text] {
            bind $w <Enter> [list apply {{btn accent_dark} {
                $btn configure -bg $accent_dark
                foreach child [winfo children $btn] {
                    $child configure -bg $accent_dark
                }
            }} $run_btn [::RMSDTK::Theme::get_color accent_dark]]

            bind $w <Leave> [list apply {{btn accent} {
                $btn configure -bg $accent
                foreach child [winfo children $btn] {
                    $child configure -bg $accent
                }
            }} $run_btn $accent]

            bind $w <Button-1> {::RMSDTK::Controls::run_current_tab}
        }

        # ===== EXPORT MENUBUTTON =====
        set export_btn [frame $btn_frame.export -bg $normal_bg -cursor hand2]
        pack $export_btn -side left -padx 4

        if {[::RMSDTK::Icons::exists save]} {
            label $export_btn.icon -image [::RMSDTK::Icons::get save medium] \
                -bg $normal_bg -padx 2
        } else {
            label $export_btn.icon -text "\u2913" -font IconFont \
                -bg $normal_bg -padx 2
        }
        label $export_btn.text -text "Export \u25BE" -font BodyFont \
            -bg $normal_bg -padx 2
        pack $export_btn.icon -side left
        pack $export_btn.text -side left -padx {0 4}

        # Export dropdown menu
        set export_menu [menu $export_btn.menu -tearoff 0 -font BodyFont]
        if {[::RMSDTK::Icons::exists clipboard]} {
            $export_menu add command -label "Export as CSV" \
                -image [::RMSDTK::Icons::get clipboard small] -compound left \
                -command {::RMSDTK::Controls::export_current_tab csv}
        } else {
            $export_menu add command -label "Export as CSV" -command {
                ::RMSDTK::Controls::export_current_tab csv
            }
        }
        if {[::RMSDTK::Icons::exists picture]} {
            $export_menu add command -label "Export as PNG" \
                -image [::RMSDTK::Icons::get picture small] -compound left \
                -command {::RMSDTK::Controls::export_current_tab png}
        } else {
            $export_menu add command -label "Export as PNG" -command {
                ::RMSDTK::Controls::export_current_tab png
            }
        }
        if {[::RMSDTK::Icons::exists document]} {
            $export_menu add command -label "Export as PostScript" \
                -image [::RMSDTK::Icons::get document small] -compound left \
                -command {::RMSDTK::Controls::export_current_tab ps}
        } else {
            $export_menu add command -label "Export as PostScript" -command {
                ::RMSDTK::Controls::export_current_tab ps
            }
        }
        if {[::RMSDTK::Icons::exists palette]} {
            $export_menu add command -label "Export as SVG" \
                -image [::RMSDTK::Icons::get palette small] -compound left \
                -command {::RMSDTK::Controls::export_current_tab svg}
        } else {
            $export_menu add command -label "Export as SVG" -command {
                ::RMSDTK::Controls::export_current_tab svg
            }
        }

        # Bind hover and click for Export button
        foreach w [list $export_btn $export_btn.icon $export_btn.text] {
            bind $w <Enter> [list apply {{btn hover_bg} {
                $btn configure -bg $hover_bg
                foreach child [winfo children $btn] {
                    $child configure -bg $hover_bg
                }
            }} $export_btn $hover_bg]

            bind $w <Leave> [list apply {{btn normal_bg} {
                $btn configure -bg $normal_bg
                foreach child [winfo children $btn] {
                    $child configure -bg $normal_bg
                }
            }} $export_btn $normal_bg]

            bind $w <Button-1> [list apply {{menu btn} {
                set x [winfo rootx $btn]
                set y [expr {[winfo rooty $btn] + [winfo height $btn]}]
                tk_popup $menu $x $y
            }} $export_menu $export_btn]
        }

        # ===== RESET MENUBUTTON =====
        set reset_btn [frame $btn_frame.reset -bg $normal_bg -cursor hand2]
        pack $reset_btn -side left -padx 4

        if {[::RMSDTK::Icons::exists refresh]} {
            label $reset_btn.icon -image [::RMSDTK::Icons::get refresh medium] \
                -bg $normal_bg -padx 2
        } else {
            label $reset_btn.icon -text "\u21BB" -font IconFont \
                -bg $normal_bg -padx 2
        }
        label $reset_btn.text -text "Reset \u25BE" -font BodyFont \
            -bg $normal_bg -padx 2
        pack $reset_btn.icon -side left
        pack $reset_btn.text -side left -padx {0 4}

        # Reset dropdown menu
        set reset_menu [menu $reset_btn.menu -tearoff 0 -font BodyFont]
        if {[::RMSDTK::Icons::exists refresh]} {
            $reset_menu add command -label "Reset Current Tab" \
                -image [::RMSDTK::Icons::get refresh small] -compound left \
                -command {::RMSDTK::Controls::reset_current_tab}
        } else {
            $reset_menu add command -label "Reset Current Tab" -command {
                ::RMSDTK::Controls::reset_current_tab
            }
        }
        if {[::RMSDTK::Icons::exists trash]} {
            $reset_menu add command -label "Reset All Tabs" \
                -image [::RMSDTK::Icons::get trash small] -compound left \
                -command {::RMSDTK::reset_all}
        } else {
            $reset_menu add command -label "Reset All Tabs" -command {
                ::RMSDTK::reset_all
            }
        }

        # Bind hover and click for Reset button
        foreach w [list $reset_btn $reset_btn.icon $reset_btn.text] {
            bind $w <Enter> [list apply {{btn hover_bg} {
                $btn configure -bg $hover_bg
                foreach child [winfo children $btn] {
                    $child configure -bg $hover_bg
                }
            }} $reset_btn $hover_bg]

            bind $w <Leave> [list apply {{btn normal_bg} {
                $btn configure -bg $normal_bg
                foreach child [winfo children $btn] {
                    $child configure -bg $normal_bg
                }
            }} $reset_btn $normal_bg]

            bind $w <Button-1> [list apply {{menu btn} {
                set x [winfo rootx $btn]
                set y [expr {[winfo rooty $btn] + [winfo height $btn]}]
                tk_popup $menu $x $y
            }} $reset_menu $reset_btn]
        }

        # ===== COLOR MENUBUTTON =====
        set color_btn [frame $btn_frame.color -bg $normal_bg -cursor hand2]
        pack $color_btn -side left -padx 4

        if {[::RMSDTK::Icons::exists palette]} {
            label $color_btn.icon -image [::RMSDTK::Icons::get palette medium] \
                -bg $normal_bg -padx 2
        } else {
            label $color_btn.icon -text "\u25D0" -font IconFont \
                -bg $normal_bg -padx 2
        }
        label $color_btn.text -text "Color \u25BE" -font BodyFont \
            -bg $normal_bg -padx 2
        pack $color_btn.icon -side left
        pack $color_btn.text -side left -padx {0 4}

        # Color dropdown menu - will be populated dynamically based on active tab
        set color_menu [menu $color_btn.menu -tearoff 0 -font BodyFont \
            -postcommand [list ::RMSDTK::Controls::populate_color_menu $color_btn.menu]]

        # Bind hover and click for Color button
        foreach w [list $color_btn $color_btn.icon $color_btn.text] {
            bind $w <Enter> [list apply {{btn hover_bg} {
                $btn configure -bg $hover_bg
                foreach child [winfo children $btn] {
                    $child configure -bg $hover_bg
                }
            }} $color_btn $hover_bg]

            bind $w <Leave> [list apply {{btn normal_bg} {
                $btn configure -bg $normal_bg
                foreach child [winfo children $btn] {
                    $child configure -bg $normal_bg
                }
            }} $color_btn $normal_bg]

            bind $w <Button-1> [list apply {{menu btn} {
                set x [winfo rootx $btn]
                set y [expr {[winfo rooty $btn] + [winfo height $btn]}]
                tk_popup $menu $x $y
            }} $color_menu $color_btn]
        }

        # ===== SETTINGS BUTTON =====
        set settings_btn [frame $btn_frame.settings -bg $normal_bg -cursor hand2]
        pack $settings_btn -side left -padx 4

        if {[::RMSDTK::Icons::exists gear]} {
            label $settings_btn.icon -image [::RMSDTK::Icons::get gear medium] \
                -bg $normal_bg -padx 2
        } else {
            label $settings_btn.icon -text "\u2699" -font IconFont \
                -bg $normal_bg -padx 2
        }
        label $settings_btn.text -text "Settings" -font BodyFont \
            -bg $normal_bg -padx 2
        pack $settings_btn.icon -side left
        pack $settings_btn.text -side left -padx {0 4}

        # Bind hover and click for Settings button
        foreach w [list $settings_btn $settings_btn.icon $settings_btn.text] {
            bind $w <Enter> [list apply {{btn hover_bg} {
                $btn configure -bg $hover_bg
                foreach child [winfo children $btn] {
                    $child configure -bg $hover_bg
                }
            }} $settings_btn $hover_bg]

            bind $w <Leave> [list apply {{btn normal_bg} {
                $btn configure -bg $normal_bg
                foreach child [winfo children $btn] {
                    $child configure -bg $normal_bg
                }
            }} $settings_btn $normal_bg]

            bind $w <Button-1> {::RMSDTK::Dialogs::Settings::show}
        }

        # Add separator line at bottom of toolbar
        frame $toolbar.sep -height 1 -bg [::RMSDTK::Theme::get_color group_border]
        pack $toolbar.sep -side bottom -fill x

        return $toolbar
    }

    # Legacy create_controls - now calls create_toolbar
    proc create_controls {parent} {
        return [create_toolbar $parent]
    }

    # Optional: Update export button states based on data availability
    proc update_export_states {} {
        set tabType [get_active_tab]

        # You could enable/disable export buttons based on whether
        # the current tab has data to export
        # This is optional but improves user experience
    }

    # Populate color menu dynamically based on active tab
    proc populate_color_menu {menu} {
        # Clear existing menu items
        $menu delete 0 end

        set tabType [get_active_tab]

        # Get icons for menu items
        set palette_icon ""
        set gear_icon ""
        set info_icon ""
        if {[::RMSDTK::Icons::exists palette]} {
            set palette_icon [::RMSDTK::Icons::get palette small]
        }
        if {[::RMSDTK::Icons::exists gear]} {
            set gear_icon [::RMSDTK::Icons::get gear small]
        }
        if {[::RMSDTK::Icons::exists info]} {
            set info_icon [::RMSDTK::Icons::get info small]
        }

        switch $tabType {
            "rmsd" {
                # RMSD: Per-frame analysis - choose User field variant
                if {$palette_icon ne ""} {
                    $menu add command -label "Map to User" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_rmsd_coloring user}
                    $menu add command -label "Map to User2" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_rmsd_coloring user2}
                    $menu add command -label "Map to User3" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_rmsd_coloring user3}
                    $menu add command -label "Map to User4" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_rmsd_coloring user4}
                } else {
                    $menu add command -label "Map to User" \
                        -command {::RMSDTK::Controls::apply_rmsd_coloring user}
                    $menu add command -label "Map to User2" \
                        -command {::RMSDTK::Controls::apply_rmsd_coloring user2}
                    $menu add command -label "Map to User3" \
                        -command {::RMSDTK::Controls::apply_rmsd_coloring user3}
                    $menu add command -label "Map to User4" \
                        -command {::RMSDTK::Controls::apply_rmsd_coloring user4}
                }
                $menu add separator
                if {$gear_icon ne ""} {
                    $menu add command -label "Range Settings..." -image $gear_icon -compound left \
                        -command {::RMSDTK::Controls::show_color_settings_dialog rmsd}
                } else {
                    $menu add command -label "Range Settings..." \
                        -command {::RMSDTK::Controls::show_color_settings_dialog rmsd}
                }
                $menu add separator
                if {$info_icon ne ""} {
                    $menu add command -label "RMSD values change per frame" -image $info_icon -compound left -state disabled
                } else {
                    $menu add command -label "RMSD values change per frame" -state disabled
                }
            }
            "rmsf" {
                # RMSF: Single value per residue - map to static fields
                if {$palette_icon ne ""} {
                    $menu add command -label "Map to Beta (B-factor)" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_rmsf_coloring beta}
                    $menu add command -label "Map to Occupancy" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_rmsf_coloring occupancy}
                    $menu add command -label "Map to Charge" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_rmsf_coloring charge}
                } else {
                    $menu add command -label "Map to Beta (B-factor)" \
                        -command {::RMSDTK::Controls::apply_rmsf_coloring beta}
                    $menu add command -label "Map to Occupancy" \
                        -command {::RMSDTK::Controls::apply_rmsf_coloring occupancy}
                    $menu add command -label "Map to Charge" \
                        -command {::RMSDTK::Controls::apply_rmsf_coloring charge}
                }
                $menu add separator
                if {$gear_icon ne ""} {
                    $menu add command -label "Range Settings..." -image $gear_icon -compound left \
                        -command {::RMSDTK::Controls::show_color_settings_dialog rmsf}
                } else {
                    $menu add command -label "Range Settings..." \
                        -command {::RMSDTK::Controls::show_color_settings_dialog rmsf}
                }
                $menu add separator
                if {$info_icon ne ""} {
                    $menu add command -label "RMSF is constant across trajectory" -image $info_icon -compound left -state disabled
                } else {
                    $menu add command -label "RMSF is constant across trajectory" -state disabled
                }
            }
            "wrmsd" {
                # wRMSD: Windowed RMSF - can map to Beta (single window) or User fields (per-frame)
                if {$palette_icon ne ""} {
                    $menu add command -label "Map Window to Beta..." -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::show_wrmsd_window_dialog}
                    $menu add separator
                    $menu add command -label "Map to User" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_wrmsd_coloring user}
                    $menu add command -label "Map to User2" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_wrmsd_coloring user2}
                    $menu add command -label "Map to User3" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_wrmsd_coloring user3}
                    $menu add command -label "Map to User4" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_wrmsd_coloring user4}
                } else {
                    $menu add command -label "Map Window to Beta..." \
                        -command {::RMSDTK::Controls::show_wrmsd_window_dialog}
                    $menu add separator
                    $menu add command -label "Map to User" \
                        -command {::RMSDTK::Controls::apply_wrmsd_coloring user}
                    $menu add command -label "Map to User2" \
                        -command {::RMSDTK::Controls::apply_wrmsd_coloring user2}
                    $menu add command -label "Map to User3" \
                        -command {::RMSDTK::Controls::apply_wrmsd_coloring user3}
                    $menu add command -label "Map to User4" \
                        -command {::RMSDTK::Controls::apply_wrmsd_coloring user4}
                }
                $menu add separator
                if {$info_icon ne ""} {
                    $menu add command -label "User fields change per window" -image $info_icon -compound left -state disabled
                } else {
                    $menu add command -label "User fields change per window" -state disabled
                }
            }
            "heatmap" {
                # Ensure colormap swatches are created
                init_colormap_swatches

                # Heatmap colormap selection with gradient swatches
                $menu add command -label "Rainbow" \
                    -image [create_colormap_swatch rainbow] -compound left \
                    -command {::RMSDTK::Controls::set_heatmap_colormap rainbow}
                $menu add command -label "Viridis" \
                    -image [create_colormap_swatch viridis] -compound left \
                    -command {::RMSDTK::Controls::set_heatmap_colormap viridis}
                $menu add command -label "Heat" \
                    -image [create_colormap_swatch heat] -compound left \
                    -command {::RMSDTK::Controls::set_heatmap_colormap heat}
                $menu add command -label "Cool" \
                    -image [create_colormap_swatch cool] -compound left \
                    -command {::RMSDTK::Controls::set_heatmap_colormap cool}
                $menu add command -label "Grayscale" \
                    -image [create_colormap_swatch grayscale] -compound left \
                    -command {::RMSDTK::Controls::set_heatmap_colormap grayscale}
                $menu add separator
                # Structure coloring options
                if {$palette_icon ne ""} {
                    $menu add command -label "Map Window to Beta..." -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::show_heatmap_window_dialog}
                    $menu add command -label "Map to User" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_heatmap_coloring user}
                    $menu add command -label "Map to User2" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_heatmap_coloring user2}
                    $menu add command -label "Map to User3" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_heatmap_coloring user3}
                    $menu add command -label "Map to User4" -image $palette_icon -compound left \
                        -command {::RMSDTK::Controls::apply_heatmap_coloring user4}
                } else {
                    $menu add command -label "Map Window to Beta..." \
                        -command {::RMSDTK::Controls::show_heatmap_window_dialog}
                    $menu add command -label "Map to User" \
                        -command {::RMSDTK::Controls::apply_heatmap_coloring user}
                    $menu add command -label "Map to User2" \
                        -command {::RMSDTK::Controls::apply_heatmap_coloring user2}
                    $menu add command -label "Map to User3" \
                        -command {::RMSDTK::Controls::apply_heatmap_coloring user3}
                    $menu add command -label "Map to User4" \
                        -command {::RMSDTK::Controls::apply_heatmap_coloring user4}
                }
            }
            default {
                if {$info_icon ne ""} {
                    $menu add command -label "Select RMSD, RMSF, wRMSD, or Heatmap tab first" -image $info_icon -compound left -state disabled
                } else {
                    $menu add command -label "Select RMSD, RMSF, wRMSD, or Heatmap tab first" -state disabled
                }
            }
        }
    }

    # Apply RMSD coloring (per-frame) to specified user field
    proc apply_rmsd_coloring {target_field} {
        if {[catch {
            set result [::RMSDTK::StructureColor::map_rmsd_to_field $target_field]
            set mol_count [dict get $result molecules]
            set min_val [format "%.2f" [dict get $result min]]
            set max_val [format "%.2f" [dict get $result max]]

            # Field-specific display name
            switch $target_field {
                "user"  { set field_name "User" }
                "user2" { set field_name "User2" }
                "user3" { set field_name "User3" }
                "user4" { set field_name "User4" }
            }

            ::RMSDTK::StatusBar::idle "Mapped RMSD to $field_name for $mol_count molecule(s) ($min_val - $max_val Å)"
            tk_messageBox -icon info -title "RMSD Mapped to $field_name" \
                -message "Mapped RMSD values to $field_name field for $mol_count molecule(s).\n\nRMSD range: $min_val - $max_val Å\n\nIn VMD Graphics > Representations:\n  • Coloring Method: $field_name\n\nNote: $field_name values change per frame (trajectory-aware)."
        } err]} {
            tk_messageBox -icon error -title "Coloring Error" -message $err
        }
    }

    # Apply RMSF coloring to specified field (Beta, Occupancy, Charge, or User)
    proc apply_rmsf_coloring {target_field} {
        if {[catch {
            set result [::RMSDTK::StructureColor::map_rmsf_to_field $target_field]
            set mol_count [dict get $result molecules]
            set min_val [format "%.2f" [dict get $result min]]
            set max_val [format "%.2f" [dict get $result max]]

            # Field-specific messages
            switch $target_field {
                "beta" {
                    set field_name "Beta (B-factor)"
                    set coloring_method "Beta"
                }
                "occupancy" {
                    set field_name "Occupancy"
                    set coloring_method "Occupancy"
                }
                "charge" {
                    set field_name "Charge"
                    set coloring_method "Charge"
                }
            }

            ::RMSDTK::StatusBar::idle "Mapped RMSF to $field_name for $mol_count molecule(s) ($min_val - $max_val Å)"
            tk_messageBox -icon info -title "RMSF Mapped to $field_name" \
                -message "Mapped RMSF values to $field_name field for $mol_count molecule(s).\n\nRMSF range: $min_val - $max_val Å\n\nIn VMD Graphics > Representations:\n  • Coloring Method: $coloring_method\n\nNote: $field_name is constant across all frames."
        } err]} {
            tk_messageBox -icon error -title "Coloring Error" -message $err
        }
    }

    # Apply wRMSD coloring to specified user field (per-frame based on windows)
    proc apply_wrmsd_coloring {target_field} {
        if {[catch {
            set result [::RMSDTK::StructureColor::map_wrmsd_to_field $target_field]
            set mol_count [dict get $result molecules]
            set min_val [format "%.2f" [dict get $result min]]
            set max_val [format "%.2f" [dict get $result max]]

            ::RMSDTK::StatusBar::idle "Mapped wRMSD to $target_field for $mol_count molecule(s) ($min_val - $max_val Å)"
            tk_messageBox -icon info -title "wRMSD Mapped to $target_field" \
                -message "Mapped wRMSD values to $target_field field for $mol_count molecule(s).\n\nwRMSD range: $min_val - $max_val Å\n\nIn VMD Graphics > Representations:\n  • Coloring Method: $target_field\n\nNote: $target_field values change based on each window's frame range."
        } err]} {
            tk_messageBox -icon error -title "Coloring Error" -message $err
        }
    }

    # Show dialog to select wRMSD window for Beta mapping
    proc show_wrmsd_window_dialog {} {
        variable wrmsd_selected_window

        # Check if wRMSD data exists
        set windows [::RMSDTK::Data::retrieve wrmsd_windows]
        if {[llength $windows] == 0} {
            tk_messageBox -icon warning -title "No Data" \
                -message "No wRMSD data available.\nCalculate wRMSD first."
            return
        }

        set dlg .wrmsd_window_dialog
        if {[winfo exists $dlg]} {
            destroy $dlg
        }

        toplevel $dlg
        wm title $dlg "Map wRMSD Window to Beta"
        wm resizable $dlg 0 0

        # Main frame
        set main [ttk::frame $dlg.main -padding 10]
        pack $main -fill both -expand 1

        # Instructions
        ttk::label $main.info -text "Select a window to map its RMSF values to the Beta field:" \
            -wraplength 300 -justify left
        pack $main.info -anchor w -pady {0 10}

        # Window selector
        ttk::frame $main.selector
        pack $main.selector -fill x -pady 5

        ttk::label $main.selector.lbl -text "Window:"
        ttk::combobox $main.selector.combo -values $windows -width 20 \
            -textvariable ::RMSDTK::Controls::wrmsd_selected_window -state readonly
        pack $main.selector.lbl -side left -padx {0 10}
        pack $main.selector.combo -side left -fill x -expand 1

        # Select first window by default
        set wrmsd_selected_window [lindex $windows 0]

        # Frame range info - calculate from window index
        set step [::RMSDTK::Config::get windowStep]
        ttk::label $main.range_lbl -text "Frame range: 0-[expr {$step - 1}]" \
            -foreground "#666666"
        pack $main.range_lbl -anchor w -pady {5 0}

        # Update range label when selection changes
        bind $main.selector.combo <<ComboboxSelected>> [list apply {{lbl windows step} {
            set win $::RMSDTK::Controls::wrmsd_selected_window
            set idx [lsearch -exact $windows $win]
            if {$idx >= 0} {
                set start [expr {$idx * $step}]
                set end [expr {$start + $step - 1}]
                $lbl configure -text "Frame range: $start-$end"
            } else {
                $lbl configure -text "Frame range: $win"
            }
        }} $main.range_lbl $windows $step]

        # Note
        ttk::label $main.note -text "Note: Beta field is static across all frames.\nThis maps the selected window's per-residue RMSF values." \
            -foreground "#888888" -wraplength 300 -justify left
        pack $main.note -anchor w -pady {10 0}

        # Buttons
        ttk::frame $main.buttons
        pack $main.buttons -fill x -pady {15 0}

        ttk::button $main.buttons.apply -text "Apply" -command [list apply {{dlg} {
            set win $::RMSDTK::Controls::wrmsd_selected_window
            if {$win eq ""} {
                tk_messageBox -icon warning -title "No Selection" -message "Please select a window."
                return
            }
            destroy $dlg
            ::RMSDTK::Controls::apply_wrmsd_window_to_beta $win
        }} $dlg]
        ttk::button $main.buttons.cancel -text "Cancel" -command [list destroy $dlg]

        pack $main.buttons.cancel -side right -padx {5 0}
        pack $main.buttons.apply -side right

        # Center dialog
        wm transient $dlg [::RMSDTK::GUI::get_window]
        wm geometry $dlg +[expr {[winfo rootx [::RMSDTK::GUI::get_window]] + 100}]+[expr {[winfo rooty [::RMSDTK::GUI::get_window]] + 100}]
    }

    # Apply a specific wRMSD window's values to Beta field
    proc apply_wrmsd_window_to_beta {window_label} {
        if {[catch {
            set result [::RMSDTK::StructureColor::map_wrmsd_window_to_beta $window_label]
            set mol_count [dict get $result molecules]
            set min_val [format "%.2f" [dict get $result min]]
            set max_val [format "%.2f" [dict get $result max]]

            ::RMSDTK::StatusBar::idle "Mapped wRMSD window '$window_label' to Beta for $mol_count molecule(s)"
            tk_messageBox -icon info -title "wRMSD Window Mapped to Beta" \
                -message "Mapped wRMSD window '$window_label' to Beta field for $mol_count molecule(s).\n\nwRMSD range: $min_val - $max_val Å\n\nIn VMD Graphics > Representations:\n  • Coloring Method: Beta\n\nNote: Beta values are constant across all frames."
        } err]} {
            tk_messageBox -icon error -title "Coloring Error" -message $err
        }
    }

    # Set heatmap colormap and redraw
    proc set_heatmap_colormap {scheme} {
        # Update config
        ::RMSDTK::Config::setval colorScheme $scheme

        # Redraw heatmap
        catch {::RMSDTK::Heatmap::redraw_autofit}

        ::RMSDTK::StatusBar::idle "Colormap changed to [string totitle $scheme]"
        puts "Heatmap colormap set to: $scheme"
    }

    # Apply Heatmap coloring to specified user field (per-frame based on windows)
    proc apply_heatmap_coloring {target_field} {
        if {[catch {
            set result [::RMSDTK::StructureColor::map_heatmap_to_field $target_field]
            set mol_count [dict get $result molecules]
            set min_val [format "%.2f" [dict get $result min]]
            set max_val [format "%.2f" [dict get $result max]]

            ::RMSDTK::StatusBar::idle "Mapped Heatmap to $target_field for $mol_count molecule(s) ($min_val - $max_val Å)"
            tk_messageBox -icon info -title "Heatmap Mapped to $target_field" \
                -message "Mapped Heatmap values to $target_field field for $mol_count molecule(s).\n\nValue range: $min_val - $max_val Å\n\nIn VMD Graphics > Representations:\n  • Coloring Method: $target_field\n\nNote: $target_field values change based on each window's frame range."
        } err]} {
            tk_messageBox -icon error -title "Coloring Error" -message $err
        }
    }

    # Show dialog to select Heatmap window for Beta mapping
    proc show_heatmap_window_dialog {} {
        variable heatmap_selected_window

        # Check if Heatmap data exists
        set windows [::RMSDTK::Data::retrieve heatmap_windows]
        if {[llength $windows] == 0} {
            tk_messageBox -icon warning -title "No Data" \
                -message "No Heatmap data available.\nCalculate Heatmap first."
            return
        }

        set dlg .heatmap_window_dialog
        if {[winfo exists $dlg]} {
            destroy $dlg
        }

        toplevel $dlg
        wm title $dlg "Map Heatmap Window to Beta"
        wm resizable $dlg 0 0

        # Main frame
        set main [ttk::frame $dlg.main -padding 10]
        pack $main -fill both -expand 1

        # Instructions
        ttk::label $main.info -text "Select a window to map its RMSF values to the Beta field:" \
            -wraplength 300 -justify left
        pack $main.info -anchor w -pady {0 10}

        # Window selector
        ttk::frame $main.selector
        pack $main.selector -fill x -pady 5

        ttk::label $main.selector.lbl -text "Window:"
        ttk::combobox $main.selector.combo -values $windows -width 30 \
            -textvariable ::RMSDTK::Controls::heatmap_selected_window -state readonly
        pack $main.selector.lbl -side left -padx {0 10}
        pack $main.selector.combo -side left -fill x -expand 1

        # Select first window by default
        set heatmap_selected_window [lindex $windows 0]

        # Note
        ttk::label $main.note -text "Note: Beta field is static across all frames.\nThis maps the selected window's per-residue RMSF values." \
            -foreground "#888888" -wraplength 300 -justify left
        pack $main.note -anchor w -pady {10 0}

        # Buttons
        ttk::frame $main.buttons
        pack $main.buttons -fill x -pady {15 0}

        ttk::button $main.buttons.apply -text "Apply" -command [list apply {{dlg} {
            set win $::RMSDTK::Controls::heatmap_selected_window
            if {$win eq ""} {
                tk_messageBox -icon warning -title "No Selection" -message "Please select a window."
                return
            }
            destroy $dlg
            ::RMSDTK::Controls::apply_heatmap_window_to_beta $win
        }} $dlg]
        ttk::button $main.buttons.cancel -text "Cancel" -command [list destroy $dlg]

        pack $main.buttons.cancel -side right -padx {5 0}
        pack $main.buttons.apply -side right

        # Center dialog
        wm transient $dlg [::RMSDTK::GUI::get_window]
        wm geometry $dlg +[expr {[winfo rootx [::RMSDTK::GUI::get_window]] + 100}]+[expr {[winfo rooty [::RMSDTK::GUI::get_window]] + 100}]
    }

    # Apply a specific Heatmap window's values to Beta field
    proc apply_heatmap_window_to_beta {window_label} {
        if {[catch {
            set result [::RMSDTK::StructureColor::map_heatmap_window_to_beta $window_label]
            set mol_count [dict get $result molecules]
            set min_val [format "%.2f" [dict get $result min]]
            set max_val [format "%.2f" [dict get $result max]]

            ::RMSDTK::StatusBar::idle "Mapped Heatmap window to Beta for $mol_count molecule(s)"
            tk_messageBox -icon info -title "Heatmap Window Mapped to Beta" \
                -message "Mapped Heatmap window to Beta field for $mol_count molecule(s).\n\nValue range: $min_val - $max_val Å\n\nIn VMD Graphics > Representations:\n  • Coloring Method: Beta\n\nNote: Beta values are constant across all frames."
        } err]} {
            tk_messageBox -icon error -title "Coloring Error" -message $err
        }
    }

    # Legacy function for backwards compatibility
    proc apply_color_by_rmsd {} {
        set tabType [get_active_tab]
        switch $tabType {
            "rmsd" { apply_rmsd_coloring user }
            "rmsf" { apply_rmsf_coloring beta }
            default {
                tk_messageBox -icon info -title "Color by Analysis" \
                    -message "Color by analysis is available for RMSD and RMSF tabs.\nSwitch to the appropriate tab first."
            }
        }
    }

    # Show color range settings dialog
    proc show_color_settings_dialog {analysis_type} {
        variable color_settings_field

        set dlg .color_settings_dialog
        if {[winfo exists $dlg]} {
            destroy $dlg
        }

        toplevel $dlg
        wm title $dlg "Color Range Settings"
        wm resizable $dlg 0 0

        # Get detected range from data
        set detected_min 0.0
        set detected_max 10.0
        if {[catch {
            if {$analysis_type eq "rmsd"} {
                set range [::RMSDTK::StructureColor::get_rmsd_range]
            } else {
                set range [::RMSDTK::StructureColor::get_rmsf_range]
            }
            set detected_min [dict get $range min]
            set detected_max [dict get $range max]
        }]} {
            # No data yet, use defaults
        }

        # Initialize field selection variable
        if {$analysis_type eq "rmsd"} {
            set color_settings_field "user"
        } else {
            set color_settings_field "beta"
        }

        # Main frame
        set main [ttk::frame $dlg.main -padding 10]
        pack $main -fill both -expand 1

        # Detected range info
        ttk::label $main.detected_lbl -text "Detected range:" -font BodyFont
        ttk::label $main.detected_val -text "[format %.3f $detected_min] - [format %.3f $detected_max] Å" \
            -font BodyFont -foreground gray
        grid $main.detected_lbl -row 0 -column 0 -sticky w -pady {0 10}
        grid $main.detected_val -row 0 -column 1 -columnspan 2 -sticky w -pady {0 10} -padx {10 0}

        # Use custom range checkbox
        ttk::checkbutton $main.use_custom -text "Use custom range" \
            -variable ::RMSDTK::Config::settings(colorRangeUseCustom) \
            -command [list ::RMSDTK::Controls::on_custom_toggle $dlg $detected_min $detected_max]
        grid $main.use_custom -row 1 -column 0 -columnspan 3 -sticky w -pady {0 10}

        # Min value
        ttk::label $main.min_lbl -text "Min:" -font BodyFont
        ttk::entry $main.min_entry -width 12 -font BodyFont
        grid $main.min_lbl -row 2 -column 0 -sticky w -pady 2
        grid $main.min_entry -row 2 -column 1 -columnspan 2 -sticky w -pady 2 -padx {10 0}

        # Max value
        ttk::label $main.max_lbl -text "Max:" -font BodyFont
        ttk::entry $main.max_entry -width 12 -font BodyFont
        grid $main.max_lbl -row 3 -column 0 -sticky w -pady 2
        grid $main.max_entry -row 3 -column 1 -columnspan 2 -sticky w -pady 2 -padx {10 0}

        # Initialize entry values
        if {[::RMSDTK::Config::get colorRangeUseCustom]} {
            $main.min_entry insert 0 [format "%.3f" [::RMSDTK::Config::get colorRangeMin]]
            $main.max_entry insert 0 [format "%.3f" [::RMSDTK::Config::get colorRangeMax]]
        } else {
            $main.min_entry insert 0 [format "%.3f" $detected_min]
            $main.max_entry insert 0 [format "%.3f" $detected_max]
            $main.min_entry configure -state disabled
            $main.max_entry configure -state disabled
        }

        # Separator
        ttk::separator $main.sep -orient horizontal
        grid $main.sep -row 4 -column 0 -columnspan 3 -sticky ew -pady 10

        # Map to field label
        ttk::label $main.field_lbl -text "Map to field:" -font BodyFont
        grid $main.field_lbl -row 5 -column 0 -sticky w -pady {0 5}

        # Field selection - different options based on analysis type
        ttk::frame $main.fields
        grid $main.fields -row 6 -column 0 -columnspan 3 -sticky w -pady {0 10}

        if {$analysis_type eq "rmsd"} {
            ttk::radiobutton $main.fields.user -text "User" \
                -variable ::RMSDTK::Controls::color_settings_field -value "user"
            ttk::radiobutton $main.fields.user2 -text "User2" \
                -variable ::RMSDTK::Controls::color_settings_field -value "user2"
            ttk::radiobutton $main.fields.user3 -text "User3" \
                -variable ::RMSDTK::Controls::color_settings_field -value "user3"
            ttk::radiobutton $main.fields.user4 -text "User4" \
                -variable ::RMSDTK::Controls::color_settings_field -value "user4"
            pack $main.fields.user $main.fields.user2 $main.fields.user3 $main.fields.user4 \
                -side left -padx {0 10}
        } else {
            ttk::radiobutton $main.fields.beta -text "Beta" \
                -variable ::RMSDTK::Controls::color_settings_field -value "beta"
            ttk::radiobutton $main.fields.occupancy -text "Occupancy" \
                -variable ::RMSDTK::Controls::color_settings_field -value "occupancy"
            ttk::radiobutton $main.fields.charge -text "Charge" \
                -variable ::RMSDTK::Controls::color_settings_field -value "charge"
            pack $main.fields.beta $main.fields.occupancy $main.fields.charge \
                -side left -padx {0 10}
        }

        # Button frame
        ttk::frame $main.buttons
        grid $main.buttons -row 7 -column 0 -columnspan 3 -pady {10 0}

        ttk::button $main.buttons.auto -text "Auto" -width 8 \
            -command [list ::RMSDTK::Controls::reset_to_auto $dlg $detected_min $detected_max]
        ttk::button $main.buttons.apply -text "Apply" -width 8 \
            -command [list ::RMSDTK::Controls::apply_color_settings_and_map $dlg $analysis_type]
        ttk::button $main.buttons.cancel -text "Cancel" -width 8 \
            -command [list destroy $dlg]

        pack $main.buttons.auto -side left -padx 2
        pack $main.buttons.apply -side left -padx 2
        pack $main.buttons.cancel -side left -padx 2

        # Center dialog on parent window
        wm transient $dlg [::RMSDTK::GUI::get_window]
        wm geometry $dlg +[expr {[winfo rootx [::RMSDTK::GUI::get_window]] + 50}]+[expr {[winfo rooty [::RMSDTK::GUI::get_window]] + 50}]
    }

    # Handle custom range checkbox toggle
    proc on_custom_toggle {dlg detected_min detected_max} {
        set use_custom [::RMSDTK::Config::get colorRangeUseCustom]
        set min_entry $dlg.main.min_entry
        set max_entry $dlg.main.max_entry

        if {$use_custom} {
            $min_entry configure -state normal
            $max_entry configure -state normal
        } else {
            $min_entry configure -state normal
            $max_entry configure -state normal
            $min_entry delete 0 end
            $max_entry delete 0 end
            $min_entry insert 0 [format "%.3f" $detected_min]
            $max_entry insert 0 [format "%.3f" $detected_max]
            $min_entry configure -state disabled
            $max_entry configure -state disabled
        }
    }

    # Reset to auto-detected values
    proc reset_to_auto {dlg detected_min detected_max} {
        ::RMSDTK::Config::setval colorRangeUseCustom 0
        ::RMSDTK::Config::setval colorRangeMin $detected_min
        ::RMSDTK::Config::setval colorRangeMax $detected_max

        set min_entry $dlg.main.min_entry
        set max_entry $dlg.main.max_entry

        $min_entry configure -state normal
        $max_entry configure -state normal
        $min_entry delete 0 end
        $max_entry delete 0 end
        $min_entry insert 0 [format "%.3f" $detected_min]
        $max_entry insert 0 [format "%.3f" $detected_max]
        $min_entry configure -state disabled
        $max_entry configure -state disabled
    }

    # Apply color settings and map to selected field
    proc apply_color_settings_and_map {dlg analysis_type} {
        variable color_settings_field

        set min_entry $dlg.main.min_entry
        set max_entry $dlg.main.max_entry

        set min_val [$min_entry get]
        set max_val [$max_entry get]

        # Validate
        if {![string is double -strict $min_val] || ![string is double -strict $max_val]} {
            tk_messageBox -icon error -title "Invalid Input" \
                -message "Min and Max must be valid numbers."
            return
        }

        if {$min_val >= $max_val} {
            tk_messageBox -icon error -title "Invalid Range" \
                -message "Min must be less than Max."
            return
        }

        # Save settings
        ::RMSDTK::Config::setval colorRangeMin $min_val
        ::RMSDTK::Config::setval colorRangeMax $max_val

        set target_field $color_settings_field

        if {[::RMSDTK::Config::get colorRangeUseCustom]} {
            puts "Applying color with custom range: $min_val - $max_val to $target_field"
        } else {
            puts "Applying color with auto range to $target_field"
        }

        destroy $dlg

        # Apply coloring to selected field
        if {$analysis_type eq "rmsd"} {
            apply_rmsd_coloring $target_field
        } else {
            apply_rmsf_coloring $target_field
        }
    }
}

proc ::RMSDTK::reset_all {} {
    ::RMSDTK::Plots::clear_all
    ::RMSDTK::Data::clear all
    ::RMSDTK::Heatmap::clear_all
    ::RMSDTK::Controls::clear_all_alerts
    puts "All plots and data have been reset."
}
