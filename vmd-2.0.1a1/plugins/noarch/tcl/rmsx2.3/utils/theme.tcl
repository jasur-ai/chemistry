################################################################################
# Theme and Style Configuration Module
# Modern GUI Theme with Professional Color Palette
################################################################################

namespace eval ::RMSDTK::Theme {
    # =========================================================================
    # COLOR PALETTE - Modern Professional Blue-Gray Theme
    # =========================================================================
    variable colors
    # Color palette definitions (comments must be inline with ;#)
    array set colors {
        ribbon_bg       "#e8eef7"
        tab_active      "#ffffff"
        tab_inactive    "#d0d8e8"
        panel_bg        "#f5f5f5"
        canvas_bg       "#ffffff"
        group_border    "#b0b8c8"
        separator       "#c0c8d8"
        button_hover    "#cce4f7"
        button_pressed  "#a8d4f0"
        accent          "#2860a0"
        accent_light    "#e3f2fd"
        accent_dark     "#1a4070"
        success         "#4caf50"
        success_bg      "#e8f5e9"
        warning         "#ff9800"
        warning_bg      "#fff3e0"
        error           "#e53935"
        error_bg        "#ffebee"
        headerBg        "#37474f"
        headerFg        "#ffffff"
        rowBg           "#ffffff"
        rowFg           "#333333"
        rowAltBg        "#f8f9fa"
        selectedBg      "#2860a0"
        selectedFg      "#ffffff"
        focusBg         "#2860a0"
        focusFg         "#ffffff"
        statusbar_bg    "#37474f"
        statusbar_fg    "#ffffff"
        statusbar_secondary "#aaaaaa"
        disabledFg      "#999999"
        disabledBg      "#e8e8e8"
    }

    # =========================================================================
    # FONT CONFIGURATION - Improved Readability
    # =========================================================================
    variable fonts
    # Font configuration: family, sizes for different contexts
    array set fonts {
        family        "Helvetica"
        size          11
        labelSize     11
        headerSize    12
        smallSize     10
        titleSize     14
        iconSize      22
        largeIconSize 25
        monoFamily    "Courier"
        tableSize     12
        checkboxSize  16
    }

    # Track if theme has been initialized
    variable initialized 0

    # =========================================================================
    # UI SCALING SYSTEM
    # =========================================================================
    # Current scale factor (1.0 = small, 1.25 = medium, 1.5 = large)
    variable scale_factor 1.0
    variable current_scale "small"

    # Scale presets with all scalable values
    variable scale_presets
    array set scale_presets {
        small,factor        1.0
        small,base_font     11
        small,label_font    11
        small,header_font   12
        small,small_font    10
        small,title_font    14
        small,icon_font     22
        small,large_icon    25
        small,table_font    12
        small,checkbox_font 16
        small,spacing       8
        small,window_width  765
        small,window_height 468
        small,default_width 808
        small,default_height 510
        small,left_min      220
        small,right_min     510
        small,col_checkbox  36
        small,col_molid     30
        small,col_name      120
        small,col_start     50
        small,col_end       50
        small,col_step      45
        small,indicator     16
        small,cell_width    8
        small,cell_height   8
        small,margin_x      30
        small,margin_y      30
        small,rowheight     22
        small,plot_min_width  400
        small,plot_min_height 300
        small,plot_font       12
        small,plot_title_font 14
        small,colorbar_width  40

        medium,factor       1.25
        medium,base_font    14
        medium,label_font   14
        medium,header_font  15
        medium,small_font   12
        medium,title_font   18
        medium,icon_font    28
        medium,large_icon   31
        medium,table_font   14
        medium,checkbox_font 20
        medium,spacing      10
        medium,window_width 956
        medium,window_height 585
        medium,default_width 1010
        medium,default_height 638
        medium,left_min     275
        medium,right_min    638
        medium,col_checkbox 45
        medium,col_molid    38
        medium,col_name     150
        medium,col_start    63
        medium,col_end      63
        medium,col_step     56
        medium,indicator    20
        medium,cell_width   10
        medium,cell_height  10
        medium,margin_x     38
        medium,margin_y     38
        medium,rowheight    28
        medium,plot_min_width  500
        medium,plot_min_height 375
        medium,plot_font       15
        medium,plot_title_font 18
        medium,colorbar_width  50

        large,factor        1.5
        large,base_font     17
        large,label_font    17
        large,header_font   18
        large,small_font    14
        large,title_font    21
        large,icon_font     33
        large,large_icon    38
        large,table_font    17
        large,checkbox_font 24
        large,spacing       12
        large,window_width  1148
        large,window_height 702
        large,default_width 1212
        large,default_height 765
        large,left_min      330
        large,right_min     765
        large,col_checkbox  54
        large,col_molid     45
        large,col_name      180
        large,col_start     75
        large,col_end       75
        large,col_step      68
        large,indicator     24
        large,cell_width    12
        large,cell_height   12
        large,margin_x      45
        large,margin_y      45
        large,rowheight     34
        large,plot_min_width  600
        large,plot_min_height 450
        large,plot_font       18
        large,plot_title_font 21
        large,colorbar_width  60
    }

    # Molecule color palette for multi-molecule analysis
    # Colorblind-accessible palette
    variable molecule_palette {
        "#1f77b4"
        "#ff7f0e"
        "#2ca02c"
        "#d62728"
        "#9467bd"
        "#8c564b"
        "#e377c2"
        "#7f7f7f"
        "#bcbd22"
        "#17becf"
    }

    # Unselected molecule indicator color
    variable unselected_color "#CCCCCC"

    # =========================================================================
    # INITIALIZATION
    # =========================================================================
    proc init {} {
        variable initialized

        if {$initialized} return

        create_named_fonts
        apply_theme
        set initialized 1
    }

    # Create named fonts for consistent usage across the application
    proc create_named_fonts {} {
        variable fonts

        # Destroy existing fonts if they exist (for reinitialization)
        foreach fname {TitleFont GroupFont BodyFont SmallFont MonoFont TableFont IconFont LargeIconFont HeaderFont} {
            catch {font delete $fname}
        }

        # Create named fonts
        font create TitleFont -family $fonts(family) -size $fonts(titleSize) -weight bold
        font create HeaderFont -family $fonts(family) -size $fonts(headerSize) -weight bold
        font create GroupFont -family $fonts(family) -size $fonts(smallSize)
        font create BodyFont -family $fonts(family) -size $fonts(size)
        font create SmallFont -family $fonts(family) -size $fonts(smallSize)
        font create MonoFont -family $fonts(monoFamily) -size $fonts(size)
        font create TableFont -family $fonts(family) -size $fonts(smallSize)
        font create IconFont -family $fonts(family) -size $fonts(iconSize)
        font create LargeIconFont -family $fonts(family) -size $fonts(largeIconSize)
    }

    # =========================================================================
    # THEME APPLICATION
    # =========================================================================
    proc apply_theme {} {
        variable fonts
        variable colors

        # Configure all widget styles
        configure_treeview_style
        configure_label_styles
        configure_button_styles
        configure_entry_styles
        configure_labelframe_styles
        configure_notebook_styles
        configure_scrollbar_styles
        configure_progressbar_styles
        configure_checkbutton_styles
        configure_radiobutton_styles
        configure_menubutton_styles

        puts "Theme applied: Modern Blue-Gray (font=$fonts(family) size=$fonts(size))"
    }

    # =========================================================================
    # TREEVIEW (TABLE) STYLING
    # =========================================================================
    proc configure_treeview_style {} {
        variable fonts
        variable colors

        # Table records and headers both use tableSize (12)
        set treefont [list $fonts(family) $fonts(tableSize)]
        set headerfont [list $fonts(family) $fonts(tableSize)]

        # Modern dark header style
        ttk::style configure Treeview.Heading \
            -font $headerfont \
            -background $colors(headerBg) \
            -foreground $colors(headerFg) \
            -relief flat \
            -padding {8 4}

        # Header hover state
        ttk::style map Treeview.Heading \
            -background [list active "#455a64" pressed "#263238"] \
            -foreground [list active $colors(headerFg)]

        # Treeview item style - tableSize (12pt) font for rows
        ttk::style configure Treeview \
            -font $treefont \
            -background $colors(rowBg) \
            -fieldbackground $colors(rowBg) \
            -foreground $colors(rowFg) \
            -rowheight [get_row_height]

        # Selection colors
        ttk::style map Treeview \
            -background [list selected $colors(selectedBg) \
                              !selected $colors(rowBg)] \
            -foreground [list selected $colors(selectedFg)]
    }

    # Get checkbox font for molecule table (larger for visibility)
    proc get_checkbox_font {} {
        variable fonts
        return [list $fonts(family) $fonts(checkboxSize)]
    }

    # =========================================================================
    # LABEL STYLES
    # =========================================================================
    proc configure_label_styles {} {
        variable fonts
        variable colors

        set labelfont [list $fonts(family) $fonts(labelSize)]
        set smallfont [list $fonts(family) $fonts(smallSize)]

        # Standard label
        ttk::style configure TLabel \
            -font $labelfont

        # Title label style (for section headers)
        ttk::style configure Title.TLabel \
            -font [list $fonts(family) $fonts(titleSize) bold] \
            -foreground $colors(accent)

        # Header label style
        ttk::style configure Header.TLabel \
            -font [list $fonts(family) $fonts(headerSize) bold]

        # Small label style
        ttk::style configure Small.TLabel \
            -font $smallfont

        # Accent label style
        ttk::style configure Accent.TLabel \
            -font $labelfont \
            -foreground $colors(accent)

        # Error label style
        ttk::style configure Error.TLabel \
            -font $smallfont \
            -foreground $colors(error)

        # Success label style
        ttk::style configure Success.TLabel \
            -font $smallfont \
            -foreground $colors(success)

        # Warning label style
        ttk::style configure Warning.TLabel \
            -font $smallfont \
            -foreground $colors(warning)

        # Status bar label styles
        ttk::style configure StatusBar.TLabel \
            -font $labelfont \
            -background $colors(statusbar_bg) \
            -foreground $colors(statusbar_fg)

        ttk::style configure StatusBarSecondary.TLabel \
            -font $smallfont \
            -background $colors(statusbar_bg) \
            -foreground $colors(statusbar_secondary)
    }

    # =========================================================================
    # BUTTON STYLES
    # =========================================================================
    proc configure_button_styles {} {
        variable fonts
        variable colors

        set buttonfont [list $fonts(family) $fonts(size)]

        # Standard button
        ttk::style configure TButton \
            -font $buttonfont \
            -padding {12 6}

        # Primary action button (accent colored)
        ttk::style configure Primary.TButton \
            -font $buttonfont \
            -padding {12 6} \
            -background $colors(accent)

        ttk::style map Primary.TButton \
            -background [list active $colors(accent_dark) \
                              pressed $colors(accent_dark) \
                              !disabled $colors(accent)] \
            -foreground [list !disabled white]

        # Secondary button (muted)
        ttk::style configure Secondary.TButton \
            -font $buttonfont \
            -padding {12 6}

        # Toolbar button (flat style with hover)
        ttk::style configure Toolbar.TButton \
            -font $buttonfont \
            -padding {10 5} \
            -relief flat

        ttk::style map Toolbar.TButton \
            -background [list active $colors(button_hover) \
                              pressed $colors(button_pressed)] \
            -relief [list active flat pressed flat]

        # Icon button (larger padding for icons)
        ttk::style configure Icon.TButton \
            -font [list $fonts(family) $fonts(iconSize)] \
            -padding {8 4} \
            -relief flat

        ttk::style map Icon.TButton \
            -background [list active $colors(button_hover) \
                              pressed $colors(button_pressed)]

        # Large icon button (vertical layout)
        ttk::style configure LargeIcon.TButton \
            -font [list $fonts(family) $fonts(largeIconSize)] \
            -padding {12 8} \
            -relief flat

        ttk::style map LargeIcon.TButton \
            -background [list active $colors(button_hover) \
                              pressed $colors(button_pressed)]

        # Success button
        ttk::style configure Success.TButton \
            -font $buttonfont \
            -padding {12 6}

        ttk::style map Success.TButton \
            -background [list active "#43a047" pressed "#388e3c" !disabled $colors(success)] \
            -foreground [list !disabled white]

        # Danger/Error button
        ttk::style configure Danger.TButton \
            -font $buttonfont \
            -padding {12 6}

        ttk::style map Danger.TButton \
            -background [list active "#d32f2f" pressed "#c62828" !disabled $colors(error)] \
            -foreground [list !disabled white]
    }

    # =========================================================================
    # ENTRY STYLES
    # =========================================================================
    proc configure_entry_styles {} {
        variable fonts
        variable colors

        # Use named font BodyFont so it updates automatically when scale changes
        ttk::style configure TEntry \
            -font BodyFont \
            -padding {6 4}

        ttk::style configure TCombobox \
            -font BodyFont \
            -padding {6 4}

        ttk::style map TEntry \
            -fieldbackground [list focus $colors(accent_light) \
                                   !focus white] \
            -bordercolor [list focus $colors(accent) !focus "#cccccc"]

        ttk::style map TCombobox \
            -fieldbackground [list focus $colors(accent_light) \
                                   !focus white]

        # Configure the combobox dropdown listbox font (not covered by TCombobox style)
        option add *TCombobox*Listbox.font BodyFont
    }

    # =========================================================================
    # LABELFRAME STYLES
    # =========================================================================
    proc configure_labelframe_styles {} {
        variable fonts
        variable colors

        set framefont [list $fonts(family) $fonts(labelSize)]

        ttk::style configure TLabelframe \
            -padding {8 8 8 8}

        ttk::style configure TLabelframe.Label \
            -font $framefont \
            -foreground $colors(accent)
    }

    # =========================================================================
    # NOTEBOOK (TAB) STYLES
    # =========================================================================
    proc configure_notebook_styles {} {
        variable fonts
        variable colors

        set tabfont [list $fonts(family) $fonts(size)]
        set tabfont_bold [list $fonts(family) $fonts(size) bold]

        ttk::style configure TNotebook \
            -background $colors(ribbon_bg)

        ttk::style configure TNotebook.Tab \
            -font $tabfont \
            -padding {12 6}

        ttk::style map TNotebook.Tab \
            -background [list selected $colors(tab_active) \
                              !selected $colors(tab_inactive)] \
            -foreground [list selected $colors(accent) \
                              !selected "#666666"] \
            -font [list selected $tabfont_bold \
                        !selected $tabfont] \
            -padding [list selected {12 6} \
                           !selected {12 6}] \
            -expand [list selected {0 0 0 0} \
                          !selected {0 0 0 0}]
    }

    # =========================================================================
    # SCROLLBAR STYLES
    # =========================================================================
    proc configure_scrollbar_styles {} {
        variable colors

        ttk::style configure TScrollbar \
            -background $colors(panel_bg) \
            -troughcolor $colors(ribbon_bg)
    }

    # =========================================================================
    # PROGRESSBAR STYLES
    # =========================================================================
    proc configure_progressbar_styles {} {
        variable colors

        ttk::style configure TProgressbar \
            -background $colors(accent) \
            -troughcolor $colors(ribbon_bg)

        # Success progressbar
        ttk::style configure Success.Horizontal.TProgressbar \
            -background $colors(success)

        # Warning progressbar
        ttk::style configure Warning.Horizontal.TProgressbar \
            -background $colors(warning)
    }

    # =========================================================================
    # CHECKBUTTON STYLES
    # =========================================================================
    proc configure_checkbutton_styles {} {
        variable fonts
        variable colors

        set checkfont [list $fonts(family) $fonts(size)]

        ttk::style configure TCheckbutton \
            -font $checkfont

        ttk::style map TCheckbutton \
            -background [list active $colors(button_hover)]
    }

    # =========================================================================
    # RADIOBUTTON STYLES
    # =========================================================================
    proc configure_radiobutton_styles {} {
        variable fonts
        variable colors

        set radiofont [list $fonts(family) $fonts(size)]

        ttk::style configure TRadiobutton \
            -font $radiofont

        ttk::style map TRadiobutton \
            -background [list active $colors(button_hover)]
    }

    # =========================================================================
    # MENUBUTTON STYLES
    # =========================================================================
    proc configure_menubutton_styles {} {
        variable fonts
        variable colors

        set menufont [list $fonts(family) $fonts(size)]

        ttk::style configure TMenubutton \
            -font $menufont \
            -padding {10 5}

        ttk::style map TMenubutton \
            -background [list active $colors(button_hover) \
                              pressed $colors(button_pressed)]

        # Toolbar menubutton (flat)
        ttk::style configure Toolbar.TMenubutton \
            -font $menufont \
            -padding {10 5} \
            -relief flat

        ttk::style map Toolbar.TMenubutton \
            -background [list active $colors(button_hover) \
                              pressed $colors(button_pressed)] \
            -relief [list active flat pressed flat]
    }

    # =========================================================================
    # UTILITY FUNCTIONS
    # =========================================================================

    # Get a font specification
    proc get_font {{type "normal"}} {
        variable fonts

        switch $type {
            "normal"     { return [list $fonts(family) $fonts(size)] }
            "small"      { return [list $fonts(family) $fonts(smallSize)] }
            "label"      { return [list $fonts(family) $fonts(labelSize)] }
            "header"     { return [list $fonts(family) $fonts(headerSize) bold] }
            "title"      { return [list $fonts(family) $fonts(titleSize) bold] }
            "bold"       { return [list $fonts(family) $fonts(size) bold] }
            "mono"       { return [list $fonts(monoFamily) $fonts(size)] }
            "icon"       { return [list $fonts(family) $fonts(iconSize)] }
            "largeicon"  { return [list $fonts(family) $fonts(largeIconSize)] }
            default      { return [list $fonts(family) $fonts(size)] }
        }
    }

    # Get a color value
    proc get_color {name} {
        variable colors

        if {[info exists colors($name)]} {
            return $colors($name)
        }
        return "#000000"
    }

    # Get spacing value (scaled grid system)
    proc get_spacing {{multiplier 1}} {
        set base_spacing [get_scale_preset spacing]
        return [expr {$base_spacing * $multiplier}]
    }

    # =========================================================================
    # UI SCALING FUNCTIONS
    # =========================================================================

    # Get a value from scale presets
    proc get_scale_preset {key} {
        variable scale_presets
        variable current_scale

        set preset_key "${current_scale},${key}"
        if {[info exists scale_presets($preset_key)]} {
            return $scale_presets($preset_key)
        }
        # Fallback to small preset
        set fallback_key "small,${key}"
        if {[info exists scale_presets($fallback_key)]} {
            return $scale_presets($fallback_key)
        }
        return 0
    }

    # Get the current scale factor
    proc get_scale_factor {} {
        variable scale_factor
        return $scale_factor
    }

    # Get current scale name
    proc get_current_scale {} {
        variable current_scale
        return $current_scale
    }

    # Set the UI scale and refresh all elements
    proc set_ui_scale {scale_name} {
        variable scale_factor
        variable scale_presets
        variable current_scale
        variable fonts

        # Validate scale name
        if {$scale_name ni {small medium large}} {
            puts "Warning: Invalid scale '$scale_name', using 'small'"
            set scale_name "small"
        }

        set current_scale $scale_name
        set scale_factor $scale_presets(${scale_name},factor)

        # Update fonts array with scaled values
        set fonts(size) $scale_presets(${scale_name},base_font)
        set fonts(labelSize) $scale_presets(${scale_name},label_font)
        set fonts(headerSize) $scale_presets(${scale_name},header_font)
        set fonts(smallSize) $scale_presets(${scale_name},small_font)
        set fonts(titleSize) $scale_presets(${scale_name},title_font)
        set fonts(iconSize) $scale_presets(${scale_name},icon_font)
        set fonts(largeIconSize) $scale_presets(${scale_name},large_icon)
        set fonts(tableSize) $scale_presets(${scale_name},table_font)
        set fonts(checkboxSize) $scale_presets(${scale_name},checkbox_font)

        # Save to config
        ::RMSDTK::Config::setval uiScale $scale_name

        # Recreate fonts and re-apply theme
        create_named_fonts
        apply_theme

        # Refresh UI components if window exists
        refresh_ui_scale

        puts "UI Scale set to: $scale_name (factor: $scale_factor)"
    }

    # Refresh all UI components after scale change
    proc refresh_ui_scale {} {
        # Check if main window exists
        set w [::RMSDTK::GUI::get_window]
        if {$w eq "" || ![winfo exists $w]} {
            return
        }

        # Update window constraints
        set min_width [get_scale_preset window_width]
        set min_height [get_scale_preset window_height]
        wm minsize $w $min_width $min_height

        # Get current window size
        set current_width [winfo width $w]
        set current_height [winfo height $w]

        # If current size is smaller than new minimum, resize
        if {$current_width < $min_width || $current_height < $min_height} {
            set new_width [expr {max($current_width, $min_width)}]
            set new_height [expr {max($current_height, $min_height)}]
            wm geometry $w "${new_width}x${new_height}"
        }

        # Update panedwindow sash position for new scale
        # (left pane minimum width changes with scale)
        catch {
            set paned [::RMSDTK::GUI::get_paned]
            if {$paned ne "" && [winfo exists $paned]} {
                set left_min [get_left_pane_min]
                set current_sash [$paned sashpos 0]
                # Only adjust if current sash is less than new minimum
                if {$current_sash < $left_min} {
                    $paned sashpos 0 $left_min
                }
            }
        }

        # Refresh molecule table columns if it exists
        catch {::RMSDTK::MoleculeTable::refresh_column_widths}

        # Refresh status bar indicator if it exists
        catch {::RMSDTK::StatusBar::refresh_indicator}

        # Refresh input panel fonts (left panel)
        catch {::RMSDTK::Input::refresh_fonts}

        # Refresh plots with new scaled line widths and fonts
        catch {::RMSDTK::Plots::refresh_for_scale}

        # Invalidate heatmap cache and redraw if visible
        catch {
            ::RMSDTK::Heatmap::invalidate_cache
            # Only redraw if there's data
            if {[::RMSDTK::Data::exists heatmap_data]} {
                ::RMSDTK::Heatmap::redraw_autofit
            }
        }

        update idletasks
    }

    # Get scaled window minimum size
    proc get_window_min_size {} {
        return [list [get_scale_preset window_width] [get_scale_preset window_height]]
    }

    # Get scaled window default size
    proc get_window_default_size {} {
        return [list [get_scale_preset default_width] [get_scale_preset default_height]]
    }

    # Get scaled left pane minimum width
    proc get_left_pane_min {} {
        return [get_scale_preset left_min]
    }

    # Get scaled right pane minimum width
    proc get_right_pane_min {} {
        return [get_scale_preset right_min]
    }

    # Get scaled column width for molecule table
    proc get_column_width {column_name} {
        switch $column_name {
            "checkbox" { return [get_scale_preset col_checkbox] }
            "molid"    { return [get_scale_preset col_molid] }
            "name"     { return [get_scale_preset col_name] }
            "start"    { return [get_scale_preset col_start] }
            "end"      { return [get_scale_preset col_end] }
            "step"     { return [get_scale_preset col_step] }
            default    { return 50 }
        }
    }

    # Get scaled status indicator size
    proc get_indicator_size {} {
        return [get_scale_preset indicator]
    }

    # Get scaled heatmap cell width
    proc get_heatmap_cell_width {} {
        return [get_scale_preset cell_width]
    }

    # Get scaled heatmap cell height
    proc get_heatmap_cell_height {} {
        return [get_scale_preset cell_height]
    }

    # Get scaled heatmap margin X
    proc get_heatmap_margin_x {} {
        return [get_scale_preset margin_x]
    }

    # Get scaled heatmap margin Y
    proc get_heatmap_margin_y {} {
        return [get_scale_preset margin_y]
    }

    # Get scaled row height for treeview
    proc get_row_height {} {
        return [get_scale_preset rowheight]
    }

    # Get scaled plot minimum width
    proc get_plot_min_width {} {
        return [get_scale_preset plot_min_width]
    }

    # Get scaled plot minimum height
    proc get_plot_min_height {} {
        return [get_scale_preset plot_min_height]
    }

    # Get scaled plot font size
    proc get_plot_font_size {} {
        return [get_scale_preset plot_font]
    }

    # Get scaled plot title font size
    proc get_plot_title_font_size {} {
        return [get_scale_preset plot_title_font]
    }

    # Get scaled colorbar width
    proc get_colorbar_width {} {
        return [get_scale_preset colorbar_width]
    }

    # =========================================================================
    # FONT CONFIGURATION FUNCTIONS
    # =========================================================================
    proc set_font_family {family} {
        variable fonts
        set fonts(family) $family
    }

    proc set_font_size {size} {
        variable fonts
        set fonts(size) $size
        set fonts(labelSize) $size
        set fonts(headerSize) [expr {$size + 1}]
        set fonts(smallSize) [expr {$size - 1}]
        set fonts(titleSize) [expr {$size + 3}]
        set fonts(iconSize) [expr {$size + 11}]
        set fonts(largeIconSize) [expr {$size + 14}]
    }

    proc set_font_sizes {normal label header small} {
        variable fonts
        set fonts(size) $normal
        set fonts(labelSize) $label
        set fonts(headerSize) $header
        set fonts(smallSize) $small
    }

    # =========================================================================
    # COLOR CONFIGURATION FUNCTIONS
    # =========================================================================
    proc set_color {name value} {
        variable colors
        if {[info exists colors($name)]} {
            set colors($name) $value
        }
    }

    proc set_selection_colors {bg fg} {
        variable colors
        set colors(selectedBg) $bg
        set colors(selectedFg) $fg
    }

    proc set_header_colors {bg fg} {
        variable colors
        set colors(headerBg) $bg
        set colors(headerFg) $fg
    }

    proc set_row_colors {bg fg} {
        variable colors
        set colors(rowBg) $bg
        set colors(rowFg) $fg
    }

    # =========================================================================
    # SETTINGS MANAGEMENT
    # =========================================================================
    proc get_settings {} {
        variable fonts
        variable colors
        variable current_scale

        return [dict create \
            fontFamily $fonts(family) \
            fontSize $fonts(size) \
            labelSize $fonts(labelSize) \
            headerSize $fonts(headerSize) \
            smallSize $fonts(smallSize) \
            headerBg $colors(headerBg) \
            headerFg $colors(headerFg) \
            rowBg $colors(rowBg) \
            rowFg $colors(rowFg) \
            selectedBg $colors(selectedBg) \
            selectedFg $colors(selectedFg) \
            accent $colors(accent) \
            uiScale $current_scale \
        ]
    }

    proc apply_settings {settings} {
        variable fonts
        variable colors

        if {[dict exists $settings fontFamily]} {
            set fonts(family) [dict get $settings fontFamily]
        }
        if {[dict exists $settings fontSize]} {
            set fonts(size) [dict get $settings fontSize]
        }
        if {[dict exists $settings labelSize]} {
            set fonts(labelSize) [dict get $settings labelSize]
        }
        if {[dict exists $settings headerSize]} {
            set fonts(headerSize) [dict get $settings headerSize]
        }
        if {[dict exists $settings smallSize]} {
            set fonts(smallSize) [dict get $settings smallSize]
        }
        if {[dict exists $settings headerBg]} {
            set colors(headerBg) [dict get $settings headerBg]
        }
        if {[dict exists $settings headerFg]} {
            set colors(headerFg) [dict get $settings headerFg]
        }
        if {[dict exists $settings rowBg]} {
            set colors(rowBg) [dict get $settings rowBg]
        }
        if {[dict exists $settings rowFg]} {
            set colors(rowFg) [dict get $settings rowFg]
        }
        if {[dict exists $settings selectedBg]} {
            set colors(selectedBg) [dict get $settings selectedBg]
        }
        if {[dict exists $settings selectedFg]} {
            set colors(selectedFg) [dict get $settings selectedFg]
        }
        if {[dict exists $settings accent]} {
            set colors(accent) [dict get $settings accent]
        }

        # Handle UI scale change (this will also recreate fonts and apply theme)
        if {[dict exists $settings uiScale]} {
            set new_scale [dict get $settings uiScale]
            set_ui_scale $new_scale
        } else {
            # Recreate fonts and re-apply theme
            create_named_fonts
            apply_theme
        }
    }

    # Reset to defaults
    proc reset_defaults {} {
        variable fonts
        variable colors
        variable current_scale
        variable scale_factor

        # Reset scale to small
        set current_scale "small"
        set scale_factor 1.0

        array set fonts {
            family      "Helvetica"
            size        11
            labelSize   11
            headerSize  12
            smallSize   10
            titleSize   14
            iconSize    22
            largeIconSize 25
            monoFamily  "Courier"
            tableSize   12
            checkboxSize 16
        }

        array set colors {
            ribbon_bg       "#e8eef7"
            tab_active      "#ffffff"
            tab_inactive    "#d0d8e8"
            panel_bg        "#f5f5f5"
            canvas_bg       "#ffffff"
            group_border    "#b0b8c8"
            separator       "#c0c8d8"
            button_hover    "#cce4f7"
            button_pressed  "#a8d4f0"
            accent          "#2860a0"
            accent_light    "#e3f2fd"
            accent_dark     "#1a4070"
            success         "#4caf50"
            success_bg      "#e8f5e9"
            warning         "#ff9800"
            warning_bg      "#fff3e0"
            error           "#e53935"
            error_bg        "#ffebee"
            headerBg        "#37474f"
            headerFg        "#ffffff"
            rowBg           "#ffffff"
            rowFg           "#333333"
            rowAltBg        "#f8f9fa"
            selectedBg      "#2860a0"
            selectedFg      "#ffffff"
            focusBg         "#2860a0"
            focusFg         "#ffffff"
            statusbar_bg    "#37474f"
            statusbar_fg    "#ffffff"
            statusbar_secondary "#aaaaaa"
            disabledFg      "#999999"
            disabledBg      "#e8e8e8"
        }

        # Save scale to config
        ::RMSDTK::Config::setval uiScale "small"

        create_named_fonts
        apply_theme
        refresh_ui_scale
    }

    # =========================================================================
    # MOLECULE PALETTE FUNCTIONS
    # =========================================================================
    proc get_molecule_color {index} {
        variable molecule_palette

        set palette_size [llength $molecule_palette]
        set color_index [expr {$index % $palette_size}]
        return [lindex $molecule_palette $color_index]
    }

    proc get_unselected_color {} {
        variable unselected_color
        return $unselected_color
    }

    proc get_molecule_palette {} {
        variable molecule_palette
        return $molecule_palette
    }

    proc get_palette_size {} {
        variable molecule_palette
        return [llength $molecule_palette]
    }

    # =========================================================================
    # HELPER PROCEDURES FOR RIBBON GROUPS
    # =========================================================================

    # Create a ribbon-style group with content area and labeled separator
    proc create_ribbon_group {parent name label} {
        variable colors
        variable fonts

        set group [ttk::frame $parent.$name]

        # Content area for controls
        set content [ttk::frame $group.content]
        pack $content -side top -fill both -expand 1 -padx 4 -pady {4 0}

        # Bottom frame with separator line and centered label
        set bottom [ttk::frame $group.bottom]
        pack $bottom -side bottom -fill x

        # Separator line
        ttk::separator $bottom.sep -orient horizontal
        pack $bottom.sep -side top -fill x -pady {2 0}

        # Centered label
        ttk::label $bottom.label -text $label -style Small.TLabel \
            -foreground "#666666" -anchor center
        pack $bottom.label -side top -pady {2 4}

        return $group
    }

    # Create a panel with title bar (accent background)
    proc create_titled_panel {parent name title} {
        variable colors

        set panel [ttk::frame $parent.$name]

        # Title bar with accent background
        set titlebar [frame $panel.titlebar -bg $colors(accent) -height 28]
        pack $titlebar -side top -fill x

        label $titlebar.title -text $title -font TitleFont \
            -bg $colors(accent) -fg white -anchor w -padx 8
        pack $titlebar.title -side left -fill y

        # Content area
        set content [ttk::frame $panel.content -padding 8]
        pack $content -side top -fill both -expand 1

        return $panel
    }
}
