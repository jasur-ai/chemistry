################################################################################
# Settings Dialog - Font and Theme Configuration
################################################################################

namespace eval ::RMSDTK::Dialogs::Settings {
    variable dialog ""

    # Temporary settings (before Apply)
    variable temp_settings
    array set temp_settings {}

    # Widget references
    variable widgets
    array set widgets {}

    # Preview treeview
    variable previewTree ""

    # Available font families
    variable font_families {
        "TkDefaultFont"
        "Helvetica"
        "Arial"
        "Courier"
        "Times"
        "TkFixedFont"
        "TkTextFont"
    }

    # Available font sizes
    variable font_sizes {7 8 9 10 11 12 13 14}

    proc show {} {
        variable dialog
        variable temp_settings

        if {[winfo exists $dialog]} {
            raise $dialog
            focus $dialog
            return
        }

        # Load current settings from Theme
        set current [::RMSDTK::Theme::get_settings]
        array set temp_settings {}
        dict for {key value} $current {
            set temp_settings($key) $value
        }

        # Load export settings from Config
        set temp_settings(csvDecimalPlaces) [::RMSDTK::Config::get csvDecimalPlaces]

        # Create dialog
        set dialog .settings_dialog
        toplevel $dialog
        wm title $dialog "Appearance Settings"
        wm resizable $dialog 0 0
        wm transient $dialog [::RMSDTK::GUI::get_window]

        # Main container
        set main [ttk::frame $dialog.main -padding "10 10 10 10"]
        pack $main -fill both -expand 1

        # Create notebook for organized sections
        set nb [ttk::notebook $main.notebook]
        pack $nb -fill both -expand 1 -pady {0 10}

        # Display settings tab (UI Scale)
        set display_tab [ttk::frame $nb.display -padding "10"]
        $nb add $display_tab -text "Display"
        create_display_settings $display_tab

        # Font settings tab
        set font_tab [ttk::frame $nb.fonts -padding "10"]
        $nb add $font_tab -text "Fonts"
        create_font_settings $font_tab

        # Colors settings tab
        set color_tab [ttk::frame $nb.colors -padding "10"]
        $nb add $color_tab -text "Colors"
        create_color_settings $color_tab

        # Export settings tab
        set export_tab [ttk::frame $nb.export -padding "10"]
        $nb add $export_tab -text "Export"
        create_export_settings $export_tab

        # Preview section
        set preview_frame [ttk::labelframe $main.preview -text "Preview" -padding "5"]
        pack $preview_frame -fill both -expand 1 -pady {0 10}
        create_preview $preview_frame

        # Button frame
        set btn_frame [ttk::frame $main.buttons]
        pack $btn_frame -fill x

        ttk::button $btn_frame.apply -text "Apply" \
            -command [namespace code apply_settings]
        ttk::button $btn_frame.reset -text "Reset to Defaults" \
            -command [namespace code reset_defaults]
        ttk::button $btn_frame.close -text "Close" \
            -command [namespace code close_dialog]

        pack $btn_frame.close -side right -padx {5 0}
        pack $btn_frame.reset -side right -padx {5 0}
        pack $btn_frame.apply -side right

        # Center dialog on parent
        center_dialog

        # Initial preview update
        update_preview
        update_csv_example
    }

    proc create_display_settings {parent} {
        variable temp_settings
        variable widgets

        # Section header
        set row 0
        ttk::label $parent.scale_header -text "Interface Size:" -font {-weight bold}
        grid $parent.scale_header -row $row -column 0 -columnspan 2 -sticky w -pady {0 10}

        # Description
        incr row
        ttk::label $parent.scale_desc -text "Adjust the overall size of all interface elements\nincluding fonts, buttons, tables, and plots." \
            -justify left -foreground "#666666"
        grid $parent.scale_desc -row $row -column 0 -columnspan 2 -sticky w -pady {0 15}

        # Scale selection
        incr row
        ttk::label $parent.scale_lbl -text "UI Scale:"
        ttk::combobox $parent.scale -values {"small" "medium" "large"} -width 12 \
            -textvariable [namespace current]::temp_settings(uiScale) \
            -state readonly
        bind $parent.scale <<ComboboxSelected>> [namespace code on_scale_changed]

        grid $parent.scale_lbl -row $row -column 0 -sticky w -padx {0 10} -pady 5
        grid $parent.scale -row $row -column 1 -sticky w -pady 5
        set widgets(uiScale) $parent.scale

        # Scale descriptions
        incr row
        ttk::separator $parent.sep1 -orient horizontal
        grid $parent.sep1 -row $row -column 0 -columnspan 2 -sticky ew -pady 15

        incr row
        ttk::label $parent.sizes_header -text "Scale Reference:" -font {-weight bold}
        grid $parent.sizes_header -row $row -column 0 -columnspan 2 -sticky w -pady {0 5}

        # Scale info table
        incr row
        set info_frame [ttk::frame $parent.info]
        grid $info_frame -row $row -column 0 -columnspan 2 -sticky w -pady 5

        ttk::label $info_frame.small_lbl -text "Small:" -font {-weight bold}
        ttk::label $info_frame.small_val -text "11pt fonts, 765x468 min window"
        grid $info_frame.small_lbl -row 0 -column 0 -sticky w -padx {0 10}
        grid $info_frame.small_val -row 0 -column 1 -sticky w

        ttk::label $info_frame.medium_lbl -text "Medium:" -font {-weight bold}
        ttk::label $info_frame.medium_val -text "14pt fonts, 956x585 min window"
        grid $info_frame.medium_lbl -row 1 -column 0 -sticky w -padx {0 10}
        grid $info_frame.medium_val -row 1 -column 1 -sticky w

        ttk::label $info_frame.large_lbl -text "Large:" -font {-weight bold}
        ttk::label $info_frame.large_val -text "17pt fonts, 1148x702 min window"
        grid $info_frame.large_lbl -row 2 -column 0 -sticky w -padx {0 10}
        grid $info_frame.large_val -row 2 -column 1 -sticky w

        # Current scale indicator
        incr row
        ttk::separator $parent.sep2 -orient horizontal
        grid $parent.sep2 -row $row -column 0 -columnspan 2 -sticky ew -pady 15

        incr row
        set current [::RMSDTK::Theme::get_current_scale]
        ttk::label $parent.current_lbl -text "Current scale: [string totitle $current]" \
            -foreground [::RMSDTK::Theme::get_color accent]
        grid $parent.current_lbl -row $row -column 0 -columnspan 2 -sticky w
        set widgets(currentScale) $parent.current_lbl

        grid columnconfigure $parent 1 -weight 1
    }

    proc on_scale_changed {} {
        variable temp_settings
        variable widgets

        # Update the current scale label
        if {[info exists widgets(currentScale)] && [winfo exists $widgets(currentScale)]} {
            set new_scale $temp_settings(uiScale)
            $widgets(currentScale) configure \
                -text "Selected: [string totitle $new_scale] (click Apply to change)"
        }
    }

    proc create_font_settings {parent} {
        variable temp_settings
        variable widgets
        variable font_families
        variable font_sizes

        # Font family
        set row 0
        ttk::label $parent.family_lbl -text "Font Family:"
        ttk::combobox $parent.family -values $font_families -width 15 \
            -textvariable [namespace current]::temp_settings(fontFamily)
        bind $parent.family <<ComboboxSelected>> [namespace code update_preview]

        grid $parent.family_lbl -row $row -column 0 -sticky w -padx {0 10} -pady 3
        grid $parent.family -row $row -column 1 -sticky ew -pady 3
        set widgets(fontFamily) $parent.family

        # Main font size
        incr row
        ttk::label $parent.size_lbl -text "Base Font Size:"
        ttk::combobox $parent.size -values $font_sizes -width 8 \
            -textvariable [namespace current]::temp_settings(fontSize)
        bind $parent.size <<ComboboxSelected>> [namespace code on_base_size_changed]

        grid $parent.size_lbl -row $row -column 0 -sticky w -padx {0 10} -pady 3
        grid $parent.size -row $row -column 1 -sticky w -pady 3
        set widgets(fontSize) $parent.size

        # Separator
        incr row
        ttk::separator $parent.sep -orient horizontal
        grid $parent.sep -row $row -column 0 -columnspan 2 -sticky ew -pady 10

        # Individual size overrides
        incr row
        ttk::label $parent.sizes_header -text "Individual Sizes:" -font {-weight bold}
        grid $parent.sizes_header -row $row -column 0 -columnspan 2 -sticky w -pady {0 5}

        # Header font size
        incr row
        ttk::label $parent.header_lbl -text "  Header Size:"
        ttk::spinbox $parent.header -from 7 -to 16 -width 5 \
            -textvariable [namespace current]::temp_settings(headerSize) \
            -command [namespace code update_preview]
        bind $parent.header <KeyRelease> [namespace code update_preview]

        grid $parent.header_lbl -row $row -column 0 -sticky w -padx {0 10} -pady 2
        grid $parent.header -row $row -column 1 -sticky w -pady 2
        set widgets(headerSize) $parent.header

        # Label font size
        incr row
        ttk::label $parent.label_lbl -text "  Label Size:"
        ttk::spinbox $parent.label_size -from 7 -to 16 -width 5 \
            -textvariable [namespace current]::temp_settings(labelSize) \
            -command [namespace code update_preview]
        bind $parent.label_size <KeyRelease> [namespace code update_preview]

        grid $parent.label_lbl -row $row -column 0 -sticky w -padx {0 10} -pady 2
        grid $parent.label_size -row $row -column 1 -sticky w -pady 2
        set widgets(labelSize) $parent.label_size

        # Small font size
        incr row
        ttk::label $parent.small_lbl -text "  Small Size:"
        ttk::spinbox $parent.small -from 6 -to 14 -width 5 \
            -textvariable [namespace current]::temp_settings(smallSize) \
            -command [namespace code update_preview]
        bind $parent.small <KeyRelease> [namespace code update_preview]

        grid $parent.small_lbl -row $row -column 0 -sticky w -padx {0 10} -pady 2
        grid $parent.small -row $row -column 1 -sticky w -pady 2
        set widgets(smallSize) $parent.small

        grid columnconfigure $parent 1 -weight 1
    }

    proc create_color_settings {parent} {
        variable temp_settings
        variable widgets

        set row 0

        # Table Header section
        ttk::label $parent.header_section -text "Table Header:" -font {-weight bold}
        grid $parent.header_section -row $row -column 0 -columnspan 3 -sticky w -pady {0 5}

        incr row
        ttk::label $parent.headerbg_lbl -text "  Background:"
        ttk::entry $parent.headerbg -width 10 \
            -textvariable [namespace current]::temp_settings(headerBg)
        ttk::button $parent.headerbg_btn -text "..." -width 3 \
            -command [namespace code {pick_color headerBg}]
        bind $parent.headerbg <KeyRelease> [namespace code update_preview]

        grid $parent.headerbg_lbl -row $row -column 0 -sticky w -padx {0 5} -pady 2
        grid $parent.headerbg -row $row -column 1 -sticky w -pady 2
        grid $parent.headerbg_btn -row $row -column 2 -sticky w -padx {2 0} -pady 2
        set widgets(headerBg) $parent.headerbg

        incr row
        ttk::label $parent.headerfg_lbl -text "  Text Color:"
        ttk::entry $parent.headerfg -width 10 \
            -textvariable [namespace current]::temp_settings(headerFg)
        ttk::button $parent.headerfg_btn -text "..." -width 3 \
            -command [namespace code {pick_color headerFg}]
        bind $parent.headerfg <KeyRelease> [namespace code update_preview]

        grid $parent.headerfg_lbl -row $row -column 0 -sticky w -padx {0 5} -pady 2
        grid $parent.headerfg -row $row -column 1 -sticky w -pady 2
        grid $parent.headerfg_btn -row $row -column 2 -sticky w -padx {2 0} -pady 2
        set widgets(headerFg) $parent.headerfg

        # Table Rows section
        incr row
        ttk::label $parent.row_section -text "Table Rows:" -font {-weight bold}
        grid $parent.row_section -row $row -column 0 -columnspan 3 -sticky w -pady {10 5}

        incr row
        ttk::label $parent.rowbg_lbl -text "  Background:"
        ttk::entry $parent.rowbg -width 10 \
            -textvariable [namespace current]::temp_settings(rowBg)
        ttk::button $parent.rowbg_btn -text "..." -width 3 \
            -command [namespace code {pick_color rowBg}]
        bind $parent.rowbg <KeyRelease> [namespace code update_preview]

        grid $parent.rowbg_lbl -row $row -column 0 -sticky w -padx {0 5} -pady 2
        grid $parent.rowbg -row $row -column 1 -sticky w -pady 2
        grid $parent.rowbg_btn -row $row -column 2 -sticky w -padx {2 0} -pady 2
        set widgets(rowBg) $parent.rowbg

        incr row
        ttk::label $parent.rowfg_lbl -text "  Text Color:"
        ttk::entry $parent.rowfg -width 10 \
            -textvariable [namespace current]::temp_settings(rowFg)
        ttk::button $parent.rowfg_btn -text "..." -width 3 \
            -command [namespace code {pick_color rowFg}]
        bind $parent.rowfg <KeyRelease> [namespace code update_preview]

        grid $parent.rowfg_lbl -row $row -column 0 -sticky w -padx {0 5} -pady 2
        grid $parent.rowfg -row $row -column 1 -sticky w -pady 2
        grid $parent.rowfg_btn -row $row -column 2 -sticky w -padx {2 0} -pady 2
        set widgets(rowFg) $parent.rowfg

        # Selection section
        incr row
        ttk::label $parent.sel_section -text "Selected Row:" -font {-weight bold}
        grid $parent.sel_section -row $row -column 0 -columnspan 3 -sticky w -pady {10 5}

        incr row
        ttk::label $parent.selbg_lbl -text "  Background:"
        ttk::entry $parent.selbg -width 10 \
            -textvariable [namespace current]::temp_settings(selectedBg)
        ttk::button $parent.selbg_btn -text "..." -width 3 \
            -command [namespace code {pick_color selectedBg}]
        bind $parent.selbg <KeyRelease> [namespace code update_preview]

        grid $parent.selbg_lbl -row $row -column 0 -sticky w -padx {0 5} -pady 2
        grid $parent.selbg -row $row -column 1 -sticky w -pady 2
        grid $parent.selbg_btn -row $row -column 2 -sticky w -padx {2 0} -pady 2
        set widgets(selectedBg) $parent.selbg

        incr row
        ttk::label $parent.selfg_lbl -text "  Text Color:"
        ttk::entry $parent.selfg -width 10 \
            -textvariable [namespace current]::temp_settings(selectedFg)
        ttk::button $parent.selfg_btn -text "..." -width 3 \
            -command [namespace code {pick_color selectedFg}]
        bind $parent.selfg <KeyRelease> [namespace code update_preview]

        grid $parent.selfg_lbl -row $row -column 0 -sticky w -padx {0 5} -pady 2
        grid $parent.selfg -row $row -column 1 -sticky w -pady 2
        grid $parent.selfg_btn -row $row -column 2 -sticky w -padx {2 0} -pady 2
        set widgets(selectedFg) $parent.selfg

        grid columnconfigure $parent 1 -weight 1
    }

    proc create_export_settings {parent} {
        variable widgets

        set row 0

        # CSV Export section
        ttk::label $parent.csv_header -text "CSV Export:" -font {-weight bold}
        grid $parent.csv_header -row $row -column 0 -columnspan 2 -sticky w -pady {0 10}

        incr row
        ttk::label $parent.csv_desc -text "Configure the output format for CSV exports." \
            -justify left -foreground "#666666"
        grid $parent.csv_desc -row $row -column 0 -columnspan 2 -sticky w -pady {0 15}

        # Decimal places setting
        incr row
        ttk::label $parent.decimals_lbl -text "Decimal Places:"
        ttk::spinbox $parent.decimals -from 1 -to 10 -width 5 \
            -textvariable [namespace current]::temp_settings(csvDecimalPlaces)
        grid $parent.decimals_lbl -row $row -column 0 -sticky w -padx {0 10} -pady 5
        grid $parent.decimals -row $row -column 1 -sticky w -pady 5
        set widgets(csvDecimalPlaces) $parent.decimals

        # Example output
        incr row
        ttk::label $parent.example_lbl -text "Example output:" -foreground "#666666"
        grid $parent.example_lbl -row $row -column 0 -sticky w -padx {0 10} -pady {15 5}

        incr row
        ttk::label $parent.example_val -text "1.234" -font {Courier 11}
        grid $parent.example_val -row $row -column 0 -columnspan 2 -sticky w -padx {20 0}
        set widgets(csvExample) $parent.example_val

        # Bind spinbox to update example
        bind $parent.decimals <<Increment>> [namespace code update_csv_example]
        bind $parent.decimals <<Decrement>> [namespace code update_csv_example]
        bind $parent.decimals <KeyRelease> [namespace code update_csv_example]

        grid columnconfigure $parent 1 -weight 1
    }

    proc update_csv_example {} {
        variable temp_settings
        variable widgets

        if {![info exists widgets(csvExample)] || ![winfo exists $widgets(csvExample)]} return

        set decimals $temp_settings(csvDecimalPlaces)
        if {![string is integer -strict $decimals] || $decimals < 1} {
            set decimals 3
        }
        if {$decimals > 10} {
            set decimals 10
        }

        set example [format "%.${decimals}f" 1.23456789012]
        $widgets(csvExample) configure -text $example
    }

    proc create_preview {parent} {
        variable previewTree

        # Create a sample treeview to preview settings
        set previewTree [ttk::treeview $parent.tree \
            -columns {id name frames status} \
            -show headings \
            -height 4 \
            -selectmode extended]

        $previewTree heading id -text "ID" -anchor w
        $previewTree heading name -text "Name" -anchor w
        $previewTree heading frames -text "Frames" -anchor center
        $previewTree heading status -text "Status" -anchor center

        $previewTree column id -width 40 -stretch 0
        $previewTree column name -width 120 -stretch 1
        $previewTree column frames -width 60 -stretch 0
        $previewTree column status -width 60 -stretch 0

        # Add sample data
        $previewTree insert {} end -id item1 -values {0 "protein.pdb" 100 "-"}
        $previewTree insert {} end -id item2 -values {1 "ligand.mol2" 50 "-"}
        $previewTree insert {} end -id item3 -values {2 "complex.psf" 200 "-"}

        # Select one item to show selection style
        $previewTree selection set item2

        pack $previewTree -fill both -expand 1

        # Add sample labels below
        set label_frame [ttk::frame $parent.labels]
        pack $label_frame -fill x -pady {5 0}

        ttk::label $label_frame.normal -text "Normal text"
        ttk::label $label_frame.small -text "Small text" -style Small.TLabel
        ttk::label $label_frame.header -text "Header text" -style Header.TLabel

        pack $label_frame.normal -side left -padx 10
        pack $label_frame.small -side left -padx 10
        pack $label_frame.header -side left -padx 10
    }

    proc update_preview {} {
        variable temp_settings
        variable previewTree

        if {![winfo exists $previewTree]} return

        # Validate values
        foreach key {fontSize headerSize labelSize smallSize} {
            if {![string is integer -strict $temp_settings($key)] || $temp_settings($key) < 6} {
                return
            }
        }

        # Create temporary style for preview
        set treefont [list $temp_settings(fontFamily) $temp_settings(fontSize)]
        set headerfont [list $temp_settings(fontFamily) $temp_settings(headerSize) bold]

        # Apply to treeview heading
        ttk::style configure Treeview.Heading \
            -font $headerfont \
            -background $temp_settings(headerBg) \
            -foreground $temp_settings(headerFg)

        # Apply to treeview items
        ttk::style configure Treeview \
            -font $treefont \
            -background $temp_settings(rowBg) \
            -foreground $temp_settings(rowFg) \
            -fieldbackground $temp_settings(rowBg) \
            -rowheight [expr {$temp_settings(fontSize) + 10}]

        # Apply selection colors
        ttk::style map Treeview \
            -background [list selected $temp_settings(selectedBg) \
                              !selected $temp_settings(rowBg)] \
            -foreground [list selected $temp_settings(selectedFg) \
                              !selected $temp_settings(rowFg)]

        # Update label styles
        ttk::style configure TLabel \
            -font [list $temp_settings(fontFamily) $temp_settings(labelSize)]
        ttk::style configure Small.TLabel \
            -font [list $temp_settings(fontFamily) $temp_settings(smallSize)]
        ttk::style configure Header.TLabel \
            -font [list $temp_settings(fontFamily) $temp_settings(headerSize) bold]
    }

    proc on_base_size_changed {} {
        variable temp_settings

        # Update related sizes when base size changes
        set base $temp_settings(fontSize)
        if {[string is integer -strict $base] && $base >= 6} {
            set temp_settings(headerSize) $base
            set temp_settings(labelSize) $base
            set temp_settings(smallSize) [expr {$base - 1}]
        }

        update_preview
    }

    proc pick_color {setting_name} {
        variable temp_settings
        variable dialog

        set current $temp_settings($setting_name)
        set color [tk_chooseColor -initialcolor $current -parent $dialog \
            -title "Choose Color"]

        if {$color ne ""} {
            set temp_settings($setting_name) $color
            update_preview
        }
    }

    proc apply_settings {} {
        variable temp_settings

        # Build settings dict for Theme
        set settings [dict create]
        foreach {key value} [array get temp_settings] {
            # Skip Config settings
            if {$key eq "csvDecimalPlaces"} continue
            dict set settings $key $value
        }

        # Apply to theme
        ::RMSDTK::Theme::apply_settings $settings

        # Apply export settings to Config
        if {[info exists temp_settings(csvDecimalPlaces)]} {
            set decimals $temp_settings(csvDecimalPlaces)
            if {[string is integer -strict $decimals] && $decimals >= 1 && $decimals <= 10} {
                ::RMSDTK::Config::setval csvDecimalPlaces $decimals
            }
        }

        puts "Settings applied"
    }

    proc reset_defaults {} {
        variable temp_settings

        # Reset theme to defaults
        ::RMSDTK::Theme::reset_defaults

        # Reload current settings
        set current [::RMSDTK::Theme::get_settings]
        array set temp_settings {}
        dict for {key value} $current {
            set temp_settings($key) $value
        }

        # Reset export settings to default
        set temp_settings(csvDecimalPlaces) 3

        update_preview
        update_csv_example
    }

    proc close_dialog {} {
        variable dialog

        if {[winfo exists $dialog]} {
            destroy $dialog
        }
        set dialog ""
    }

    proc center_dialog {} {
        variable dialog

        update idletasks

        set parent [::RMSDTK::GUI::get_window]
        if {![winfo exists $parent]} {
            set parent .
        }

        set pw [winfo width $parent]
        set ph [winfo height $parent]
        set px [winfo rootx $parent]
        set py [winfo rooty $parent]

        set dw [winfo reqwidth $dialog]
        set dh [winfo reqheight $dialog]

        set x [expr {$px + ($pw - $dw) / 2}]
        set y [expr {$py + ($ph - $dh) / 2}]

        wm geometry $dialog +$x+$y
    }
}
