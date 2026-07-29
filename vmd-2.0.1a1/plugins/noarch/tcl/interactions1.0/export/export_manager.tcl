################################################################################
# Export Manager Module
# Central dispatcher for all export operations
################################################################################

namespace eval ::Interactions::Export {
}

################################################################################
# Export Dispatchers
################################################################################

proc ::Interactions::Export::export_table_csv {} {
    set filename [tk_getSaveFile -title "Export Table as CSV" \
        -filetypes {{"CSV files" {.csv}} {"All files" {*}}} \
        -defaultextension ".csv" \
        -initialfile "interactions.csv"]

    if {$filename eq ""} {
        return
    }

    if {[catch {::Interactions::Export::CSV::export_table $filename} err]} {
        tk_messageBox -icon error -title "Export Error" \
            -message "Failed to export CSV:\n$err"
        return
    }

    ::Interactions::StatusBar::idle "Exported to $filename"
    puts "Table exported to: $filename"
}

proc ::Interactions::Export::export_timeline_csv {} {
    set filename [tk_getSaveFile -title "Export Timeline as CSV" \
        -filetypes {{"CSV files" {.csv}} {"All files" {*}}} \
        -defaultextension ".csv" \
        -initialfile "timeline.csv"]

    if {$filename eq ""} {
        return
    }

    if {[catch {::Interactions::Export::CSV::export_timeline $filename} err]} {
        tk_messageBox -icon error -title "Export Error" \
            -message "Failed to export CSV:\n$err"
        return
    }

    ::Interactions::StatusBar::idle "Exported to $filename"
    puts "Timeline exported to: $filename"
}

proc ::Interactions::Export::export_plot_png {} {
    set filename [tk_getSaveFile -title "Export Plot as PNG" \
        -filetypes {{"PNG files" {.png}} {"All files" {*}}} \
        -defaultextension ".png" \
        -initialfile "timeline.png"]

    if {$filename eq ""} {
        return
    }

    if {[catch {::Interactions::Export::Image::export_timeline_png $filename} err]} {
        tk_messageBox -icon error -title "Export Error" \
            -message "Failed to export PNG:\n$err"
        return
    }

    ::Interactions::StatusBar::idle "Exported to $filename"
    puts "Plot exported to: $filename"
}

proc ::Interactions::Export::export_heatmap_png {} {
    set filename [tk_getSaveFile -title "Export Heatmap as PNG" \
        -filetypes {{"PNG files" {.png}} {"All files" {*}}} \
        -defaultextension ".png" \
        -initialfile "heatmap.png"]

    if {$filename eq ""} {
        return
    }

    if {[catch {::Interactions::Export::Image::export_heatmap_png $filename} err]} {
        tk_messageBox -icon error -title "Export Error" \
            -message "Failed to export PNG:\n$err"
        return
    }

    ::Interactions::StatusBar::idle "Exported to $filename"
    puts "Heatmap exported to: $filename"
}

proc ::Interactions::Export::export_svg {} {
    set filename [tk_getSaveFile -title "Export as SVG" \
        -filetypes {{"SVG files" {.svg}} {"All files" {*}}} \
        -defaultextension ".svg" \
        -initialfile "interactions.svg"]

    if {$filename eq ""} {
        return
    }

    # Export based on current tab
    set tab [::Interactions::Controls::get_active_tab]

    if {[catch {
        switch $tab {
            "timeline" {
                ::Interactions::Export::SVG::export_timeline $filename
            }
            "heatmap" {
                ::Interactions::Export::SVG::export_heatmap $filename
            }
            default {
                error "SVG export not available for current tab"
            }
        }
    } err]} {
        tk_messageBox -icon error -title "Export Error" \
            -message "Failed to export SVG:\n$err"
        return
    }

    ::Interactions::StatusBar::idle "Exported to $filename"
    puts "SVG exported to: $filename"
}

puts "Interactions::Export module loaded"
