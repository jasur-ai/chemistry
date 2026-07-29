################################################################################
# Export Manager Module
################################################################################

namespace eval ::RMSDTK::Export {
    proc handle_export {type format} {
        set filename [get_save_filename $format $type]

        if {$filename eq ""} {
            return
        }

        set success 0
        set message ""

        if {[catch {
            switch $format {
                "csv" {
                    # Smart CSV export: auto-detect multi-molecule data
                    switch $type {
                        "rmsd" {
                            if {[::RMSDTK::MultiAnalysis::has_multi_rmsd]} {
                                CSV::export_multi_rmsd $filename
                            } else {
                                CSV::export_rmsd $filename
                            }
                        }
                        "rmsf" {
                            if {[::RMSDTK::MultiAnalysis::has_multi_rmsf]} {
                                CSV::export_multi_rmsf $filename
                            } else {
                                CSV::export_rmsf $filename
                            }
                        }
                        "wrmsd" { CSV::export_wrmsd $filename }
                        "heatmap" { CSV::export_heatmap $filename }
                    }
                    set success 1
                }
                "ps" {
                    set success [PostScript::export_plot $type $filename]
                }
                "png" {
                    if {$type eq "heatmap"} {
                        Image::export_heatmap_png $filename
                        set success 1
                    } else {
                        # Export plot to PNG (with automatic PS conversion)
                        set result [Image::export_plot_png $type $filename]
                        if {$result == 1} {
                            # Full success - PNG created
                            set success 1
                        } elseif {$result == 2} {
                            # Partial success - PS saved, but PNG conversion unavailable
                            set psfile "[file rootname $filename].ps"
                            set message "PostScript saved to: $psfile\n\n"
                            append message "ImageMagick not found for automatic PNG conversion.\n\n"
                            append message "To convert manually:\n"
                            append message "• Install ImageMagick: brew install imagemagick\n"
                            append message "• Or use GIMP or online converters"
                            set success 1
                        }
                    }
                }
                "svg" {
                    # SVG export - pure Tcl, always works
                    SVG::export $type $filename
                    set success 1
                }
            }
        } err]} {
            tk_messageBox -title "Export Error" -message "Export failed: $err" \
                -type ok -icon error
            return
        }
        
        if {$success} {
            if {$message eq ""} {
                set message "Export completed successfully!\nFile: $filename"
            }
            tk_messageBox -title "Export Complete" -message $message \
                -type ok -icon info
        }
    }
    
    proc get_save_filename {format type} {
        set extension ".$format"
        set typeString [string toupper $format]

        set filetypes {}
        switch $format {
            "csv" {
                set filetypes {{"CSV Files" ".csv"} {"Text Files" ".txt"} {"All Files" "*"}}
            }
            "ps" {
                set filetypes {{"PostScript" ".ps"} {"EPS" ".eps"} {"All Files" "*"}}
            }
            "png" {
                set filetypes {{"PNG Image" ".png"} {"All Files" "*"}}
            }
            "svg" {
                set filetypes {{"SVG Image" ".svg"} {"All Files" "*"}}
            }
        }

        return [tk_getSaveFile -defaultextension $extension \
            -filetypes $filetypes \
            -title "Export $type as $typeString"]
    }
}
