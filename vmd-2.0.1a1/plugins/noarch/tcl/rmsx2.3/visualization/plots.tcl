################################################################################
# Plot Management Module - Enhanced with better clearing and scaling support
################################################################################
namespace eval ::RMSDTK::Plots {
    variable plots
    array set plots {
        rmsd ""
        rmsf ""
        wrmsd ""
    }

    # Placeholder widgets for each plot type
    variable placeholders
    array set placeholders {
        rmsd ""
        rmsf ""
        wrmsd ""
    }

    # Parent containers for each plot type
    variable containers
    array set containers {
        rmsd ""
        rmsf ""
        wrmsd ""
    }

    # Plot configuration storage for recreation on scale change
    variable plot_configs
    array set plot_configs {
        rmsd,title "RMSD vs Frame"
        rmsd,xlabel "Frame"
        rmsd,ylabel "RMSD (Å)"
        rmsf,title "RMSF vs Residue"
        rmsf,xlabel "Residue"
        rmsf,ylabel "RMSF (Å)"
        wrmsd,title "wRMSD - Windowed RMSF"
        wrmsd,xlabel "Residue"
        wrmsd,ylabel "RMSF (Å)"
    }

    # Performance optimization: Cache font sizes to avoid redundant font updates
    variable cached_font_size -1
    variable cached_title_font_size -1

    # Performance optimization: Track plot dirty state to skip unnecessary replots
    variable plot_needs_replot
    array set plot_needs_replot {rmsd 0 rmsf 0 wrmsd 0}

    # Performance optimization: Track last applied font size per plot
    variable plot_last_font_size
    array set plot_last_font_size {rmsd -1 rmsf -1 wrmsd -1}

    # Get scaled line width based on current UI scale
    proc get_scaled_linewidth {} {
        set scale_factor [::RMSDTK::Theme::get_scale_factor]
        # Base line width is 2, scale proportionally
        return [expr {max(2, int(2 * $scale_factor))}]
    }

    # Get scaled font size for plot elements
    proc get_scaled_plot_font_size {} {
        return [::RMSDTK::Theme::get_plot_font_size]
    }

    # Get scaled title font size
    proc get_scaled_title_font_size {} {
        return [::RMSDTK::Theme::get_plot_title_font_size]
    }

    # Get scaled marker size
    proc get_scaled_marker_size {} {
        set scale_factor [::RMSDTK::Theme::get_scale_factor]
        return [expr {max(3, int(3 * $scale_factor))}]
    }

    # Get scaled plot minimum dimensions
    proc get_scaled_plot_min_width {} {
        return [::RMSDTK::Theme::get_plot_min_width]
    }

    proc get_scaled_plot_min_height {} {
        return [::RMSDTK::Theme::get_plot_min_height]
    }
    
    proc create_plot {type parent title xlabel ylabel} {
        variable plots
        variable placeholders
        variable containers
        variable plot_configs

        # Store configuration for later recreation
        set plot_configs($type,title) $title
        set plot_configs($type,xlabel) $xlabel
        set plot_configs($type,ylabel) $ylabel

        # Clear any existing plot first
        if {$plots($type) ne ""} {
            # Get the actual widget path from the multiplot handle
            set widget_path ""
            if {[catch {$plots($type) getpath} widget_path] == 0} {
                if {[winfo exists $widget_path]} {
                    destroy $widget_path
                }
            }
            set plots($type) ""
        }

        # Destroy existing placeholder if any
        if {$placeholders($type) ne "" && [winfo exists $placeholders($type)]} {
            destroy $placeholders($type)
        }

        # Store the parent container for later use
        set containers($type) $parent

        # Get scaled values
        set placeholder_font_size [get_scaled_plot_font_size]
        set linewidth [get_scaled_linewidth]

        # Create placeholder frame (initially visible)
        set placeholder [frame $parent.placeholder_$type -bg white]
        set placeholders($type) $placeholder

        # Create placeholder content with centered message using scaled font
        label $placeholder.msg -text "No plot available\n\nRun analysis to view $type plot" \
            -font [list -size $placeholder_font_size] -fg "#666666" -bg white -justify center
        place $placeholder.msg -relx 0.5 -rely 0.5 -anchor center

        # Grid placeholder to fill parent
        grid $placeholder -row 0 -column 0 -sticky nsew

        # Create new plot with scaled line width
        set plot [multiplot embed $parent \
            -title $title -xlabel $xlabel -ylabel $ylabel \
            -lines -linewidth $linewidth -autoscale]

        set plots($type) $plot

        # Hide menubar and scrollbars, reduce padding
        set plotWindow [$plot getpath]
        catch {
            grid forget $plotWindow.menubar
            grid forget $plotWindow.f.x
            grid forget $plotWindow.f.y

            # Reduce padding on the plot window and its frame
            $plotWindow configure -padx 0 -pady 0 -bd 0
            if {[winfo exists $plotWindow.f]} {
                $plotWindow.f configure -padx 0 -pady 0 -bd 0
            }

            # Configure the plot window to expand within its grid cell
            # This is critical for proper sizing
            grid rowconfigure $plotWindow 0 -weight 0  ;# menubar row (hidden)
            grid rowconfigure $plotWindow 1 -weight 1  ;# main content row
            grid columnconfigure $plotWindow 0 -weight 1

            # Configure the internal frame to expand
            if {[winfo exists $plotWindow.f]} {
                grid rowconfigure $plotWindow.f 0 -weight 1
                grid columnconfigure $plotWindow.f 0 -weight 1

                # Configure the canvas to expand and fill available space
                set canvas $plotWindow.f.cf
                if {[winfo exists $canvas]} {
                    grid $canvas -sticky nsew
                }
            }
        }

        # Apply scaled fonts to plot canvas if possible
        apply_scaled_fonts_to_plot $plot

        # Bind resize event to replot when canvas size changes
        bind_resize_handler $type $plot

        # Initially hide the plot and show placeholder
        grid remove [$plot getpath]

        # Ensure placeholder is visible and on top
        raise $placeholder

        return $plot
    }

    # Bind resize handler to replot when canvas size changes
    proc bind_resize_handler {type plot} {
        catch {
            set plotWindow [$plot getpath]
            if {[winfo exists $plotWindow]} {
                set canvas $plotWindow.f.cf
                if {[winfo exists $canvas]} {
                    # Bind to Configure event with debouncing
                    bind $canvas <Configure> [list ::RMSDTK::Plots::on_plot_resize $type %w %h]
                }
            }
        }
    }

    # Handle plot resize with debouncing
    variable resize_after_id
    array set resize_after_id {rmsd "" rmsf "" wrmsd ""}
    variable last_resize_size
    array set last_resize_size {rmsd,w 0 rmsd,h 0 rmsf,w 0 rmsf,h 0 wrmsd,w 0 wrmsd,h 0}

    proc on_plot_resize {type width height} {
        variable plots
        variable resize_after_id
        variable last_resize_size

        # Skip if no significant size change (avoid unnecessary redraws)
        set last_w $last_resize_size($type,w)
        set last_h $last_resize_size($type,h)

        # Only replot if size changed by more than 10 pixels
        if {abs($width - $last_w) < 10 && abs($height - $last_h) < 10} {
            return
        }

        set last_resize_size($type,w) $width
        set last_resize_size($type,h) $height

        # Cancel any pending resize
        if {$resize_after_id($type) ne ""} {
            catch {after cancel $resize_after_id($type)}
        }

        # Schedule a replot after 100ms (debounce)
        set resize_after_id($type) [after 100 [list ::RMSDTK::Plots::do_resize_replot $type]]
    }

    proc do_resize_replot {type} {
        variable plots
        variable resize_after_id
        variable last_replot_size

        set resize_after_id($type) ""

        # Only replot if plot exists and has data
        if {$plots($type) eq ""} return

        catch {
            set plotWindow [$plots($type) getpath]
            if {![winfo exists $plotWindow]} return

            set canvas $plotWindow.f.cf
            if {![winfo exists $canvas]} return

            # Get the actual canvas size from the widget
            set width [winfo width $canvas]
            set height [winfo height $canvas]

            # Only resize if we have a reasonable size
            if {$width > 50 && $height > 50} {
                # Skip replot if size hasn't changed significantly (within 5 pixels)
                set last_w $last_replot_size($type,w)
                set last_h $last_replot_size($type,h)
                if {abs($width - $last_w) < 5 && abs($height - $last_h) < 5} {
                    return
                }

                # Update cached size
                set last_replot_size($type,w) $width
                set last_replot_size($type,h) $height

                # Use multiplot's configure to update internal canw/canh and set resize flag
                $plots($type) configure -xsize $width -ysize $height

                # Force the plot to redraw at the new size
                $plots($type) replot

                # Re-apply scaled fonts after replot (force=1 since replot uses default fonts)
                apply_scaled_fonts_to_plot $plots($type) 1
            }
        }
    }

    # Apply scaled fonts and sizing to plot elements
    # Optimized: Uses efficient canvas searching and caches font state
    proc apply_scaled_fonts_to_plot {plot {force 0}} {
        variable cached_font_size
        variable cached_title_font_size

        set font_size [get_scaled_plot_font_size]
        set title_font_size [get_scaled_title_font_size]

        # Skip if fonts haven't changed (unless forced)
        if {!$force && $font_size == $cached_font_size && $title_font_size == $cached_title_font_size} {
            return
        }

        set scale_factor [::RMSDTK::Theme::get_scale_factor]

        catch {
            set plotWindow [$plot getpath]
            if {[winfo exists $plotWindow]} {
                # Try to find and configure the canvas
                set canvas $plotWindow.f.cf
                if {[winfo exists $canvas]} {
                    # Get canvas dimensions
                    set canvas_height [winfo height $canvas]
                    set title_threshold [expr {int(40 * $scale_factor)}]

                    # Optimized: Search only for text items instead of all items
                    # This avoids iterating through lines, points, rectangles, etc.
                    set text_items [$canvas find withtag text]

                    # If no text tag exists, fall back to filtering (for compatibility)
                    if {[llength $text_items] == 0} {
                        foreach item [$canvas find all] {
                            if {[$canvas type $item] eq "text"} {
                                lappend text_items $item
                            }
                        }
                    }

                    # Pre-create font specs to avoid repeated list creation
                    set title_font [list Helvetica $title_font_size bold]
                    set label_font [list Helvetica $font_size]

                    foreach item $text_items {
                        set coords [$canvas coords $item]
                        # Title is typically at the top center - use larger font
                        if {[llength $coords] >= 2} {
                            set y [lindex $coords 1]
                            # If near top of canvas, it's likely the title
                            if {$y < $title_threshold} {
                                catch {$canvas itemconfigure $item -font $title_font}
                            } else {
                                catch {$canvas itemconfigure $item -font $label_font}
                            }
                        }
                    }

                    # Update cache
                    set cached_font_size $font_size
                    set cached_title_font_size $title_font_size
                }
            }
        }
    }

    # Configure plot canvas size based on scale and available space
    # Optimized: Removed redundant update idletasks call
    proc configure_plot_canvas_size {plot} {
        catch {
            set plotWindow [$plot getpath]
            if {[winfo exists $plotWindow]} {
                # Configure the plot window grid weights
                grid rowconfigure $plotWindow 0 -weight 0
                grid rowconfigure $plotWindow 1 -weight 1
                grid columnconfigure $plotWindow 0 -weight 1

                set parent_frame $plotWindow.f
                if {[winfo exists $parent_frame]} {
                    # Configure internal frame to expand
                    grid rowconfigure $parent_frame 0 -weight 1
                    grid columnconfigure $parent_frame 0 -weight 1

                    set canvas $parent_frame.cf
                    if {[winfo exists $canvas]} {
                        # Make canvas expand with sticky
                        grid $canvas -sticky nsew

                        # Get current actual size - use reqwidth/reqheight first (no blocking)
                        # Only fall back to update idletasks if needed
                        set actual_width [winfo reqwidth $canvas]
                        set actual_height [winfo reqheight $canvas]

                        # If requested size is too small, try actual size
                        if {$actual_width < 50 || $actual_height < 50} {
                            set actual_width [winfo width $canvas]
                            set actual_height [winfo height $canvas]
                        }

                        # Use multiplot's configure to update internal canw/canh and set resize flag
                        if {$actual_width > 50 && $actual_height > 50} {
                            $plot configure -xsize $actual_width -ysize $actual_height
                        } else {
                            # Use scaled minimum as fallback
                            set min_width [get_scaled_plot_min_width]
                            set min_height [get_scaled_plot_min_height]
                            $plot configure -xsize $min_width -ysize $min_height
                        }
                    }
                }
            }
        }
    }

    # Show the placeholder and hide the plot
    proc show_placeholder {type} {
        variable plots
        variable placeholders

        if {$placeholders($type) ne "" && [winfo exists $placeholders($type)]} {
            grid $placeholders($type) -row 0 -column 0 -sticky nsew
            raise $placeholders($type)
        }

        if {$plots($type) ne ""} {
            catch {
                set plotWindow [$plots($type) getpath]
                if {[winfo exists $plotWindow]} {
                    grid remove $plotWindow
                }
            }
        }
    }

    # Hide the placeholder and show the plot
    # Optimized: Removed blocking update idletasks, uses debounced replot
    proc hide_placeholder {type} {
        variable plots
        variable placeholders
        variable containers
        variable replot_pending

        if {$placeholders($type) ne "" && [winfo exists $placeholders($type)]} {
            grid remove $placeholders($type)
        }

        if {$plots($type) ne ""} {
            catch {
                set plotWindow [$plots($type) getpath]
                if {[winfo exists $plotWindow]} {
                    # Grid the plot window with sticky nsew to fill available space
                    grid $plotWindow -row 0 -column 0 -sticky nsew
                    raise $plotWindow

                    # Ensure parent container is configured for expansion
                    set parent $containers($type)
                    if {$parent ne "" && [winfo exists $parent]} {
                        grid rowconfigure $parent 0 -weight 1
                        grid columnconfigure $parent 0 -weight 1
                    }

                    # Schedule a debounced replot (no blocking update idletasks)
                    schedule_replot $type
                }
            }
        }
    }

    # Debounced replot scheduling to prevent rapid successive replots
    variable replot_pending
    array set replot_pending {rmsd "" rmsf "" wrmsd ""}

    proc schedule_replot {type} {
        variable replot_pending

        # Cancel any pending replot for this type
        if {$replot_pending($type) ne ""} {
            catch {after cancel $replot_pending($type)}
        }

        # Schedule replot with 50ms debounce
        set replot_pending($type) [after 50 [list ::RMSDTK::Plots::force_replot_to_fit $type]]
    }

    # Force plot to fit its container
    # Optimized: Added size caching to skip unnecessary replots
    variable last_replot_size
    array set last_replot_size {rmsd,w 0 rmsd,h 0 rmsf,w 0 rmsf,h 0 wrmsd,w 0 wrmsd,h 0}

    proc force_replot_to_fit {type} {
        variable plots
        variable replot_pending
        variable last_replot_size

        # Clear pending flag
        set replot_pending($type) ""

        if {$plots($type) eq ""} return

        catch {
            set plotWindow [$plots($type) getpath]
            if {![winfo exists $plotWindow]} return

            set canvas $plotWindow.f.cf
            if {![winfo exists $canvas]} return

            # Get the actual canvas size
            set width [winfo width $canvas]
            set height [winfo height $canvas]

            # Only proceed if we have a reasonable size
            if {$width > 50 && $height > 50} {
                # Skip replot if size hasn't changed significantly (within 5 pixels)
                set last_w $last_replot_size($type,w)
                set last_h $last_replot_size($type,h)
                if {abs($width - $last_w) < 5 && abs($height - $last_h) < 5} {
                    return
                }

                # Update cached size
                set last_replot_size($type,w) $width
                set last_replot_size($type,h) $height

                # Use multiplot's configure to update internal canw/canh and set resize flag
                $plots($type) configure -xsize $width -ysize $height

                # Force replot
                $plots($type) replot

                # Apply scaled fonts (force=1 since replot redraws with default fonts)
                apply_scaled_fonts_to_plot $plots($type) 1
            }
        }
    }
    
    # Reset size cache for a plot type (call when data changes)
    proc reset_plot_cache {type} {
        variable last_replot_size
        variable replot_pending

        # Reset size cache to force replot on next show
        set last_replot_size($type,w) 0
        set last_replot_size($type,h) 0

        # Cancel any pending replot
        if {[info exists replot_pending($type)] && $replot_pending($type) ne ""} {
            catch {after cancel $replot_pending($type)}
            set replot_pending($type) ""
        }
    }

    # Reset all font caches (call when scale factor changes)
    proc reset_font_cache {} {
        variable cached_font_size
        variable cached_title_font_size

        set cached_font_size -1
        set cached_title_font_size -1
    }

    # Enhanced clear function with more thorough clearing
    proc clear_plot {type} {
        variable plots

        if {$plots($type) ne ""} {
            # Try multiple clearing methods
            catch {$plots($type) clear}
        }

        # Reset cache for this plot type
        reset_plot_cache $type

        # Show placeholder when plot is cleared
        show_placeholder $type
    }
    
    proc update_rmsd {} {
        variable plots

        if {$plots(rmsd) eq ""} {
            puts "RMSD plot not initialized"
            return
        }

        # Clear plot thoroughly before updating (but don't show placeholder yet)
        if {$plots(rmsd) ne ""} {
            catch {$plots(rmsd) clear}
        }
        ::RMSDTK::Data::clear rmsd

        # Reset cache since data is changing
        reset_plot_cache rmsd

        set data [::RMSDTK::Analysis::calculate_rmsd]

        if {[llength $data] == 0} {
            puts "No RMSD data to plot"
            show_placeholder rmsd
            return
        }

        set nframes [llength $data]
        set x [::RMSDTK::Math::range 0 [expr $nframes - 1] 1]

        # Hide placeholder and show plot
        hide_placeholder rmsd

        # Add new data with scaled line width
        set linewidth [get_scaled_linewidth]
        $plots(rmsd) add $x $data -plot -linewidth $linewidth

        # Force update and apply scaled fonts (force=1 since new data)
        catch {$plots(rmsd) replot}
        apply_scaled_fonts_to_plot $plots(rmsd) 1

        puts "RMSD plot updated with [llength $data] points"
    }
    
    proc update_rmsf {} {
        variable plots

        if {$plots(rmsf) eq ""} {
            puts "RMSF plot not initialized"
            return
        }

        # Clear plot thoroughly before updating (but don't show placeholder yet)
        if {$plots(rmsf) ne ""} {
            catch {$plots(rmsf) clear}
        }
        ::RMSDTK::Data::clear rmsf

        # Reset cache since data is changing
        reset_plot_cache rmsf

        set data [::RMSDTK::Analysis::calculate_rmsf]

        if {[llength $data] == 0} {
            puts "No RMSF data to plot"
            show_placeholder rmsf
            return
        }

        set nresidues [llength $data]

        ::RMSDTK::Data::update_residues

        set residues [::RMSDTK::Data::retrieve residues]

        if {[llength $residues] != $nresidues} {
            puts "Residue count mismatch: got [llength $residues], expected $nresidues"
            show_placeholder rmsf
            return
        }

        # Hide placeholder and show plot
        hide_placeholder rmsf

        # Add new data with scaled line width
        set linewidth [get_scaled_linewidth]
        $plots(rmsf) add $residues $data -plot -linewidth $linewidth

        # Force update and apply scaled fonts (force=1 since new data)
        catch {$plots(rmsf) replot}
        apply_scaled_fonts_to_plot $plots(rmsf) 1

        puts "RMSF plot updated with [llength $data] points"
    }
    
    proc update_wrmsd {} {
        variable plots

        if {$plots(wrmsd) eq ""} {
            puts "wRMSD plot not initialized"
            return
        }

        # Clear plot thoroughly before updating (but don't show placeholder yet)
        if {$plots(wrmsd) ne ""} {
            catch {$plots(wrmsd) clear}
        }
        ::RMSDTK::Data::clear wrmsd

        # Reset cache since data is changing
        reset_plot_cache wrmsd

        set data [::RMSDTK::Analysis::calculate_wrmsd]

        if {[llength $data] == 0} {
            puts "No wRMSD data to plot"
            show_placeholder wrmsd
            return
        }

        ::RMSDTK::Data::update_residues
        set residues [::RMSDTK::Data::retrieve residues]

        # Hide placeholder and show plot
        hide_placeholder wrmsd

        # Get scaled line width
        set linewidth [get_scaled_linewidth]

        # Add each window as a separate line
        set windowIndex 0
        foreach windowData $data {
            # Add with unique dataset names to avoid conflicts
            catch {
                $plots(wrmsd) add $residues $windowData -plot \
                    -legend "Window $windowIndex" -linewidth $linewidth
            }
            incr windowIndex
        }

        # Force update and apply scaled fonts (force=1 since new data)
        catch {$plots(wrmsd) replot}
        apply_scaled_fonts_to_plot $plots(wrmsd) 1

        puts "wRMSD plot updated with [llength $data] windows"
    }

    # Display wRMSD data from storage without recalculating
    # Used when switching between cached molecule results
    proc display_wrmsd {} {
        variable plots

        if {$plots(wrmsd) eq ""} {
            puts "wRMSD plot not initialized"
            return
        }

        # Clear plot before updating
        if {$plots(wrmsd) ne ""} {
            catch {$plots(wrmsd) clear}
        }

        # Get data from storage (already loaded from cache)
        set data [::RMSDTK::Data::retrieve wrmsd]

        if {[llength $data] == 0} {
            puts "No wRMSD data to display"
            show_placeholder wrmsd
            return
        }

        set residues [::RMSDTK::Data::retrieve residues]

        # Hide placeholder and show plot
        hide_placeholder wrmsd

        # Get scaled line width
        set linewidth [get_scaled_linewidth]

        # Add each window as a separate line
        set windowIndex 0
        foreach windowData $data {
            catch {
                $plots(wrmsd) add $residues $windowData -plot \
                    -legend "Window $windowIndex" -linewidth $linewidth
            }
            incr windowIndex
        }

        # Force update and apply scaled fonts
        catch {$plots(wrmsd) replot}
        # Force font application to ensure consistency
        apply_scaled_fonts_to_plot $plots(wrmsd) 1

        puts "wRMSD plot displayed with [llength $data] windows"
    }

    # Multi-molecule RMSD plot update
    proc update_multi_rmsd {} {
        variable plots

        if {$plots(rmsd) eq ""} {
            puts "RMSD plot not initialized"
            return
        }

        # Clear plot first (but don't show placeholder yet)
        if {$plots(rmsd) ne ""} {
            catch {$plots(rmsd) clear}
        }

        # Get multi-molecule data
        set multi_data [::RMSDTK::Data::retrieve multi_rmsd]

        if {$multi_data eq "" || [dict size $multi_data] == 0} {
            puts "No multi-molecule RMSD data to plot"
            show_placeholder rmsd
            return
        }

        # Hide placeholder and show plot
        hide_placeholder rmsd

        # Get scaled line width
        set linewidth [get_scaled_linewidth]

        # Add each molecule's data as a separate series
        set mol_count 0
        dict for {molid mol_data} $multi_data {
            # Skip molecules with errors
            if {[dict exists $mol_data error]} {
                continue
            }

            set name [dict get $mol_data name]
            set frames [dict get $mol_data frames]
            set values [dict get $mol_data values]

            if {[llength $values] == 0} continue

            # Get color for this molecule from MoleculeTable
            set color [::RMSDTK::MoleculeTable::get_molecule_color $molid]

            # Truncate name for legend
            if {[string length $name] > 15} {
                set display_name "[string range $name 0 12]..."
            } else {
                set display_name $name
            }

            # Add data series with colored indicator in legend and scaled line width
            catch {
                $plots(rmsd) add $frames $values -plot \
                    -legend "$molid: $display_name" \
                    -linecolor $color -linewidth $linewidth
            }

            incr mol_count
        }

        # Force update and apply scaled fonts
        catch {$plots(rmsd) replot}
        # Force font application since this may be called during scale refresh
        apply_scaled_fonts_to_plot $plots(rmsd) 1

        puts "Multi-molecule RMSD plot updated with $mol_count molecules"
    }

    # Multi-molecule RMSF plot update
    proc update_multi_rmsf {} {
        variable plots

        if {$plots(rmsf) eq ""} {
            puts "RMSF plot not initialized"
            return
        }

        # Clear plot first (but don't show placeholder yet)
        if {$plots(rmsf) ne ""} {
            catch {$plots(rmsf) clear}
        }

        # Get multi-molecule data
        set multi_data [::RMSDTK::Data::retrieve multi_rmsf]

        if {$multi_data eq "" || [dict size $multi_data] == 0} {
            puts "No multi-molecule RMSF data to plot"
            show_placeholder rmsf
            return
        }

        # Hide placeholder and show plot
        hide_placeholder rmsf

        # Get scaled line width
        set linewidth [get_scaled_linewidth]

        # Add each molecule's data as a separate series
        set mol_count 0
        dict for {molid mol_data} $multi_data {
            # Skip molecules with errors
            if {[dict exists $mol_data error]} {
                continue
            }

            set name [dict get $mol_data name]
            set residues [dict get $mol_data residues]
            set values [dict get $mol_data values]

            if {[llength $values] == 0} continue

            # Get color for this molecule from MoleculeTable
            set color [::RMSDTK::MoleculeTable::get_molecule_color $molid]

            # Truncate name for legend
            if {[string length $name] > 15} {
                set display_name "[string range $name 0 12]..."
            } else {
                set display_name $name
            }

            # Add data series with colored indicator in legend and scaled line width
            catch {
                $plots(rmsf) add $residues $values -plot \
                    -legend "$molid: $display_name" \
                    -linecolor $color -linewidth $linewidth
            }

            incr mol_count
        }

        # Force update and apply scaled fonts
        catch {$plots(rmsf) replot}
        # Force font application since this may be called during scale refresh
        apply_scaled_fonts_to_plot $plots(rmsf) 1

        puts "Multi-molecule RMSF plot updated with $mol_count molecules"
    }

    # Redraw multi-molecule RMSD from cache
    proc redraw_multi_rmsd {} {
        update_multi_rmsd
    }

    # Redraw multi-molecule RMSF from cache
    proc redraw_multi_rmsf {} {
        update_multi_rmsf
    }

    # Redraw functions (use cached data without recalculating)
    proc redraw_rmsd {} {
        variable plots

        if {$plots(rmsd) eq ""} {
            puts "RMSD plot not initialized"
            return
        }

        # Clear plot (but don't show placeholder yet)
        if {$plots(rmsd) ne ""} {
            catch {$plots(rmsd) clear}
        }
        set data [::RMSDTK::Data::retrieve rmsd]

        if {[llength $data] == 0} {
            puts "No RMSD data to redraw"
            show_placeholder rmsd
            return
        }

        # Hide placeholder and show plot
        hide_placeholder rmsd

        set nframes [llength $data]
        set x [::RMSDTK::Math::range 0 [expr $nframes - 1] 1]

        # Add data with scaled line width
        set linewidth [get_scaled_linewidth]
        $plots(rmsd) add $x $data -plot -linewidth $linewidth
        catch {$plots(rmsd) replot}
        # Force font application since this may be called during scale refresh
        apply_scaled_fonts_to_plot $plots(rmsd) 1

        puts "RMSD plot redrawn from cache"
    }

    proc redraw_rmsf {} {
        variable plots

        if {$plots(rmsf) eq ""} {
            puts "RMSF plot not initialized"
            return
        }

        # Clear plot (but don't show placeholder yet)
        if {$plots(rmsf) ne ""} {
            catch {$plots(rmsf) clear}
        }
        set data [::RMSDTK::Data::retrieve rmsf]

        if {[llength $data] == 0} {
            puts "No RMSF data to redraw"
            show_placeholder rmsf
            return
        }

        # Hide placeholder and show plot
        hide_placeholder rmsf

        set residues [::RMSDTK::Data::retrieve residues]

        # Add data with scaled line width
        set linewidth [get_scaled_linewidth]
        $plots(rmsf) add $residues $data -plot -linewidth $linewidth
        catch {$plots(rmsf) replot}
        # Force font application since this may be called during scale refresh
        apply_scaled_fonts_to_plot $plots(rmsf) 1

        puts "RMSF plot redrawn from cache"
    }

    proc redraw_wrmsd {} {
        variable plots

        if {$plots(wrmsd) eq ""} {
            puts "wRMSD plot not initialized"
            return
        }

        # Clear plot (but don't show placeholder yet)
        if {$plots(wrmsd) ne ""} {
            catch {$plots(wrmsd) clear}
        }
        set data [::RMSDTK::Data::retrieve wrmsd]

        if {[llength $data] == 0} {
            puts "No wRMSD data to redraw"
            show_placeholder wrmsd
            return
        }

        # Hide placeholder and show plot
        hide_placeholder wrmsd

        set residues [::RMSDTK::Data::retrieve residues]

        # Get scaled line width
        set linewidth [get_scaled_linewidth]

        # Add each window as a separate line
        set windowIndex 0
        foreach windowData $data {
            catch {
                $plots(wrmsd) add $residues $windowData -plot \
                    -legend "Window $windowIndex" -linewidth $linewidth
            }
            incr windowIndex
        }

        catch {$plots(wrmsd) replot}
        # Force font application since this may be called during scale refresh
        apply_scaled_fonts_to_plot $plots(wrmsd) 1

        puts "wRMSD plot redrawn from cache with [llength $data] windows"
    }
    
    # Update heatmap (delegates to Heatmap module)
    proc update_heatmap {} {
        # Clear any existing heatmap canvas
        if {[::RMSDTK::Data::exists heatmap_data]} {
            # Ensure canvas is cleared before drawing
            catch {::RMSDTK::Heatmap::clear}
            ::RMSDTK::Data::update_residues  
            ::RMSDTK::Heatmap::draw
            puts "Heatmap updated"
        } else {
            puts "No heatmap data available"
        }
    }
    
    # Public clear function (uses enhanced clearing)
    proc clear {type} {
        clear_plot $type
    }
    
    # Clear all plots
    proc clear_all {} {
        variable plots
        foreach type [array names plots] {
            clear_plot $type
        }
        # Also clear heatmap if it exists
        catch {::RMSDTK::Heatmap::clear_all}
    }

    # Show all placeholders (useful when resetting)
    proc show_all_placeholders {} {
        foreach type {rmsd rmsf wrmsd} {
            show_placeholder $type
        }
    }

    # Refresh all plots for scale change
    # This recreates the plots with new scaled parameters and redraws data
    proc refresh_for_scale {} {
        variable plots
        variable containers
        variable plot_configs

        puts "Refreshing plots for scale change..."

        # Reset font cache so fonts will be reapplied with new scale
        reset_font_cache

        # Reset size caches to force replot with new dimensions
        foreach type {rmsd rmsf wrmsd} {
            reset_plot_cache $type
        }

        # Recreate each plot type if it exists
        foreach type {rmsd rmsf wrmsd} {
            if {$containers($type) ne "" && [winfo exists $containers($type)]} {
                # Check if we have data to redraw
                set had_data 0
                set has_stored_data 0

                switch $type {
                    "rmsd" {
                        set multi_data [::RMSDTK::Data::retrieve multi_rmsd]
                        if {$multi_data ne "" && [dict size $multi_data] > 0} {
                            set has_stored_data 1
                        } elseif {[llength [::RMSDTK::Data::retrieve rmsd]] > 0} {
                            set has_stored_data 1
                        }
                    }
                    "rmsf" {
                        set multi_data [::RMSDTK::Data::retrieve multi_rmsf]
                        if {$multi_data ne "" && [dict size $multi_data] > 0} {
                            set has_stored_data 1
                        } elseif {[llength [::RMSDTK::Data::retrieve rmsf]] > 0} {
                            set has_stored_data 1
                        }
                    }
                    "wrmsd" {
                        if {[llength [::RMSDTK::Data::retrieve wrmsd]] > 0} {
                            set has_stored_data 1
                        }
                    }
                }

                # Also check if plot was visible
                if {$plots($type) ne ""} {
                    catch {
                        set plotWindow [$plots($type) getpath]
                        if {[winfo exists $plotWindow]} {
                            set had_data 1
                        }
                    }
                }

                # Recreate the plot with new scaled parameters
                set parent $containers($type)
                set title $plot_configs($type,title)
                set xlabel $plot_configs($type,xlabel)
                set ylabel $plot_configs($type,ylabel)

                create_plot $type $parent $title $xlabel $ylabel

                # Configure canvas size for the new scale
                configure_plot_canvas_size $plots($type)

                # Redraw data if we had some
                if {$had_data || $has_stored_data} {
                    switch $type {
                        "rmsd" {
                            # Check for multi-molecule data first
                            set multi_data [::RMSDTK::Data::retrieve multi_rmsd]
                            if {$multi_data ne "" && [dict size $multi_data] > 0} {
                                redraw_multi_rmsd
                            } else {
                                redraw_rmsd
                            }
                        }
                        "rmsf" {
                            set multi_data [::RMSDTK::Data::retrieve multi_rmsf]
                            if {$multi_data ne "" && [dict size $multi_data] > 0} {
                                redraw_multi_rmsf
                            } else {
                                redraw_rmsf
                            }
                        }
                        "wrmsd" {
                            redraw_wrmsd
                        }
                    }
                }
            }
        }

        # Force geometry update
        update idletasks

        puts "Plot refresh for scale complete"
    }

    # Update placeholder fonts when scale changes
    proc update_placeholder_fonts {} {
        variable placeholders

        set font_size [get_scaled_plot_font_size]

        foreach type {rmsd rmsf wrmsd} {
            if {$placeholders($type) ne "" && [winfo exists $placeholders($type)]} {
                set msg_widget $placeholders($type).msg
                if {[winfo exists $msg_widget]} {
                    $msg_widget configure -font [list -size $font_size]
                }
            }
        }
    }
    
    # Force refresh of a specific plot
    proc refresh {type} {
        switch $type {
            "rmsd" { update_rmsd }
            "rmsf" { update_rmsf }
            "wrmsd" { update_wrmsd }
            "heatmap" { update_heatmap }
            default { puts "Unknown plot type: $type" }
        }
    }
    
    # Force refresh of all plots
    proc refresh_all {} {
        foreach type {rmsd rmsf wrmsd heatmap} {
            catch {refresh $type}
        }
    }
    


############################################
    # MOVE TO EXPORT MODULE LATER
############################################
    # Export plot to PostScript
    proc export_postscript {type filename} {
        variable plots

        if {$plots($type) eq ""} {
            puts "Plot $type not available for export"
            return 1
        }

        # Ensure plot is up to date
        catch {$plots($type) replot}

        # Get the canvas widget from the multiplot handle
        if {[catch {$plots($type) getpath} plotWindow]} {
            puts "Error getting plot path: $plotWindow"
            return 1
        }

        set canvas "$plotWindow.f.cf"
        if {![winfo exists $canvas]} {
            puts "Canvas widget not found for $type plot"
            return 1
        }

        puts "Exporting plot $type to $filename"

        # Use the canvas postscript command directly
        update idletasks
        set bbox [$canvas bbox all]
        if {$bbox eq "" || [llength $bbox] == 0} {
            puts "Nothing to export - canvas is empty"
            return 1
        }

        if {[catch {
            $canvas postscript -file $filename \
                -x [lindex $bbox 0] -y [lindex $bbox 1] \
                -width [expr {[lindex $bbox 2] - [lindex $bbox 0]}] \
                -height [expr {[lindex $bbox 3] - [lindex $bbox 1]}]
        } err]} {
            puts "Error exporting plot: $err"
            return 1
        }

        puts "Plot exported to: $filename"
        return 0
    }
    
    # Get plot statistics
    proc get_plot_info {type} {
        variable plots
        
        if {$plots($type) ne ""} {
            set info {}
            catch {
                lappend info "Type: $type"
                lappend info "Widget: $plots($type)"
                # Try to get data count
                set datasets [$plots($type) list]
                lappend info "Datasets: [llength $datasets]"
            }
            return [join $info "\n"]
        }
        return "Plot $type not initialized"
    }
    
    # Validate plot widget
    proc validate_plot {type} {
        variable plots

        if {$plots($type) eq ""} {
            return 0
        }

        # Get the actual widget path from the multiplot handle
        # multiplot embed returns a command handle, not a widget path
        set widget_path ""
        if {[catch {$plots($type) getpath} widget_path]} {
            # If getpath fails, the plot handle is invalid
            set plots($type) ""
            return 0
        }

        # Check if the actual widget still exists
        if {![winfo exists $widget_path]} {
            set plots($type) ""
            return 0
        }

        return 1
    }
}