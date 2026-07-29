################################################################################
# Theme and Style Configuration Module
# Modern GUI Theme with Professional Color Palette
# Adapted from RMSDTK for Interactions plugin
################################################################################

namespace eval ::Interactions::Theme {
    # =========================================================================
    # COLOR PALETTE - Modern Professional Blue-Gray Theme
    # =========================================================================
    variable colors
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
        statusbar_bg    "#37474f"
        statusbar_fg    "#ffffff"
        statusbar_secondary "#aaaaaa"
        hbond_color     "#3498db"
        salt_color      "#e74c3c"
        contact_color   "#f39c12"
    }

    # =========================================================================
    # FONT CONFIGURATION
    # =========================================================================
    variable fonts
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
    variable scale_factor 1.0
    variable current_scale "small"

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
        small,window_width  850
        small,window_height 700
        small,default_width 900
        small,default_height 760
        small,left_min      240
        small,right_min     550
        small,rowheight     22
        small,plot_font     12
        small,colorbar_width 40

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
        medium,window_width 1062
        medium,window_height 850
        medium,default_width 1125
        medium,default_height 920
        medium,left_min     300
        medium,right_min    688
        medium,rowheight    28
        medium,plot_font    15
        medium,colorbar_width 50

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
        large,window_width  1275
        large,window_height 1000
        large,default_width 1350
        large,default_height 1080
        large,left_min      360
        large,right_min     825
        large,rowheight     34
        large,plot_font     18
        large,colorbar_width 60
    }

    # Interaction type colors
    variable interaction_colors
    array set interaction_colors {
        hbond    "#3498db"
        salt     "#e74c3c"
        contact  "#f39c12"
        polar    "#1abc9c"
        apolar   "#95a5a6"
    }
}

################################################################################
# INITIALIZATION
################################################################################

proc ::Interactions::Theme::init {} {
    variable initialized

    if {$initialized} return

    create_named_fonts
    apply_theme
    set initialized 1
}

proc ::Interactions::Theme::create_named_fonts {} {
    variable fonts

    foreach fname {TitleFont GroupFont BodyFont SmallFont MonoFont TableFont IconFont LargeIconFont HeaderFont} {
        catch {font delete $fname}
    }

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

################################################################################
# THEME APPLICATION
################################################################################

proc ::Interactions::Theme::apply_theme {} {
    variable fonts
    variable colors

    configure_treeview_style
    configure_label_styles
    configure_button_styles
    configure_entry_styles
    configure_labelframe_styles
    configure_notebook_styles
    configure_scrollbar_styles
    configure_checkbutton_styles

    puts "Interactions: Theme applied"
}

proc ::Interactions::Theme::configure_treeview_style {} {
    variable fonts
    variable colors

    set treefont [list $fonts(family) $fonts(tableSize)]
    set headerfont [list $fonts(family) $fonts(tableSize)]

    ttk::style configure Treeview.Heading \
        -font $headerfont \
        -background $colors(headerBg) \
        -foreground $colors(headerFg) \
        -relief flat \
        -padding {8 4}

    ttk::style map Treeview.Heading \
        -background [list active "#455a64" pressed "#263238"]

    ttk::style configure Treeview \
        -font $treefont \
        -background $colors(rowBg) \
        -fieldbackground $colors(rowBg) \
        -foreground $colors(rowFg) \
        -rowheight [get_row_height]

    ttk::style map Treeview \
        -background [list selected $colors(selectedBg)] \
        -foreground [list selected $colors(selectedFg)]
}

proc ::Interactions::Theme::configure_label_styles {} {
    variable fonts
    variable colors

    set labelfont [list $fonts(family) $fonts(labelSize)]
    set smallfont [list $fonts(family) $fonts(smallSize)]

    ttk::style configure TLabel -font $labelfont

    ttk::style configure Title.TLabel \
        -font [list $fonts(family) $fonts(titleSize) bold] \
        -foreground $colors(accent)

    ttk::style configure Header.TLabel \
        -font [list $fonts(family) $fonts(headerSize) bold]

    ttk::style configure Small.TLabel -font $smallfont

    ttk::style configure Accent.TLabel \
        -font $labelfont \
        -foreground $colors(accent)

    ttk::style configure Error.TLabel \
        -font $smallfont \
        -foreground $colors(error)

    ttk::style configure Success.TLabel \
        -font $smallfont \
        -foreground $colors(success)

    ttk::style configure StatusBar.TLabel \
        -font $labelfont \
        -background $colors(statusbar_bg) \
        -foreground $colors(statusbar_fg)
}

proc ::Interactions::Theme::configure_button_styles {} {
    variable fonts
    variable colors

    set buttonfont [list $fonts(family) $fonts(size)]

    ttk::style configure TButton \
        -font $buttonfont \
        -padding {12 6}

    ttk::style configure Primary.TButton \
        -font $buttonfont \
        -padding {12 6}

    ttk::style map Primary.TButton \
        -background [list active $colors(accent_dark) !disabled $colors(accent)] \
        -foreground [list !disabled white]

    ttk::style configure Toolbar.TButton \
        -font $buttonfont \
        -padding {10 5} \
        -relief flat

    ttk::style map Toolbar.TButton \
        -background [list active $colors(button_hover) pressed $colors(button_pressed)]
}

proc ::Interactions::Theme::configure_entry_styles {} {
    variable fonts
    variable colors

    ttk::style configure TEntry -font BodyFont -padding {6 4}
    ttk::style configure TCombobox -font BodyFont -padding {6 4}
    ttk::style configure TSpinbox -font BodyFont -padding {6 4}

    ttk::style map TEntry \
        -fieldbackground [list focus $colors(accent_light) !focus white]

    option add *TCombobox*Listbox.font BodyFont
}

proc ::Interactions::Theme::configure_labelframe_styles {} {
    variable fonts
    variable colors

    ttk::style configure TLabelframe -padding {8 8 8 8}
    ttk::style configure TLabelframe.Label \
        -font [list $fonts(family) $fonts(labelSize)] \
        -foreground $colors(accent)
}

proc ::Interactions::Theme::configure_notebook_styles {} {
    variable fonts
    variable colors

    set tabfont [list $fonts(family) $fonts(size)]
    set tabfont_bold [list $fonts(family) $fonts(size) bold]

    ttk::style configure TNotebook -background $colors(ribbon_bg)

    ttk::style configure TNotebook.Tab \
        -font $tabfont \
        -padding {12 6}

    ttk::style map TNotebook.Tab \
        -background [list selected $colors(tab_active) !selected $colors(tab_inactive)] \
        -foreground [list selected $colors(accent) !selected "#666666"] \
        -font [list selected $tabfont_bold !selected $tabfont]
}

proc ::Interactions::Theme::configure_scrollbar_styles {} {
    variable colors
    ttk::style configure TScrollbar \
        -background $colors(panel_bg) \
        -troughcolor $colors(ribbon_bg)
}

proc ::Interactions::Theme::configure_checkbutton_styles {} {
    variable fonts
    variable colors

    ttk::style configure TCheckbutton -font [list $fonts(family) $fonts(size)]
    ttk::style map TCheckbutton -background [list active $colors(button_hover)]

    ttk::style configure TRadiobutton -font [list $fonts(family) $fonts(size)]
    ttk::style map TRadiobutton -background [list active $colors(button_hover)]
}

################################################################################
# UTILITY FUNCTIONS
################################################################################

proc ::Interactions::Theme::get_color {name} {
    variable colors
    if {[info exists colors($name)]} {
        return $colors($name)
    }
    return "#000000"
}

proc ::Interactions::Theme::get_interaction_color {type} {
    variable interaction_colors
    if {[info exists interaction_colors($type)]} {
        return $interaction_colors($type)
    }
    return "#888888"
}

proc ::Interactions::Theme::get_font {{type "normal"}} {
    variable fonts
    switch $type {
        "normal"  { return [list $fonts(family) $fonts(size)] }
        "small"   { return [list $fonts(family) $fonts(smallSize)] }
        "label"   { return [list $fonts(family) $fonts(labelSize)] }
        "header"  { return [list $fonts(family) $fonts(headerSize) bold] }
        "title"   { return [list $fonts(family) $fonts(titleSize) bold] }
        "mono"    { return [list $fonts(monoFamily) $fonts(size)] }
        default   { return [list $fonts(family) $fonts(size)] }
    }
}

proc ::Interactions::Theme::get_spacing {{multiplier 1}} {
    return [expr {[get_scale_preset spacing] * $multiplier}]
}

################################################################################
# SCALING FUNCTIONS
################################################################################

proc ::Interactions::Theme::get_scale_preset {key} {
    variable scale_presets
    variable current_scale

    set preset_key "${current_scale},${key}"
    if {[info exists scale_presets($preset_key)]} {
        return $scale_presets($preset_key)
    }
    set fallback_key "small,${key}"
    if {[info exists scale_presets($fallback_key)]} {
        return $scale_presets($fallback_key)
    }
    return 0
}

proc ::Interactions::Theme::get_scale_factor {} {
    variable scale_factor
    return $scale_factor
}

proc ::Interactions::Theme::get_current_scale {} {
    variable current_scale
    return $current_scale
}

proc ::Interactions::Theme::set_ui_scale {scale_name} {
    variable scale_factor
    variable scale_presets
    variable current_scale
    variable fonts

    if {$scale_name ni {small medium large}} {
        set scale_name "small"
    }

    set current_scale $scale_name
    set scale_factor $scale_presets(${scale_name},factor)

    set fonts(size) $scale_presets(${scale_name},base_font)
    set fonts(labelSize) $scale_presets(${scale_name},label_font)
    set fonts(headerSize) $scale_presets(${scale_name},header_font)
    set fonts(smallSize) $scale_presets(${scale_name},small_font)
    set fonts(titleSize) $scale_presets(${scale_name},title_font)
    set fonts(iconSize) $scale_presets(${scale_name},icon_font)
    set fonts(largeIconSize) $scale_presets(${scale_name},large_icon)
    set fonts(tableSize) $scale_presets(${scale_name},table_font)

    ::Interactions::Config::setval uiScale $scale_name

    create_named_fonts
    apply_theme

    puts "Interactions: UI Scale set to $scale_name"
}

proc ::Interactions::Theme::get_window_min_size {} {
    return [list [get_scale_preset window_width] [get_scale_preset window_height]]
}

proc ::Interactions::Theme::get_window_default_size {} {
    return [list [get_scale_preset default_width] [get_scale_preset default_height]]
}

proc ::Interactions::Theme::get_left_pane_min {} {
    return [get_scale_preset left_min]
}

proc ::Interactions::Theme::get_right_pane_min {} {
    return [get_scale_preset right_min]
}

proc ::Interactions::Theme::get_row_height {} {
    return [get_scale_preset rowheight]
}

proc ::Interactions::Theme::get_colorbar_width {} {
    return [get_scale_preset colorbar_width]
}

puts "Interactions::Theme module loaded"
