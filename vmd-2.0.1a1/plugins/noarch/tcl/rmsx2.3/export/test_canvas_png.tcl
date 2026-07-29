################################################################################
# Test script for canvas_to_png module
#
# Run this in VMD's Tk Console to test PNG export from multiplot
#
# Usage in VMD:
#   source /path/to/test_canvas_png.tcl
#   test_canvas_png::run_all_tests
#
################################################################################

package require multiplot

# Load the canvas_to_png module
set script_dir [file dirname [info script]]
source [file join $script_dir canvas_to_png.tcl]

namespace eval test_canvas_png {

    variable test_output_dir

    proc init {} {
        variable test_output_dir
        set test_output_dir [file join [file dirname [info script]] "test_output"]
        file mkdir $test_output_dir
        puts "Test output directory: $test_output_dir"
    }

    #---------------------------------------------------------------------------
    # Test 1: Basic multiplot export
    #---------------------------------------------------------------------------
    proc test_multiplot_basic {} {
        variable test_output_dir
        puts "\n=== Test 1: Basic Multiplot Export ==="

        # Create sample data
        set x {}
        set y {}
        for {set i 0} {$i <= 100} {incr i} {
            lappend x $i
            lappend y [expr {sin($i * 0.1) * 50 + 50}]
        }

        # Create a multiplot
        set plot [multiplot -title "Sine Wave Test" \
                           -xlabel "Frame" \
                           -ylabel "Value" \
                           -lines -linewidth 2 \
                           -marker circle -radius 3 \
                           -x $x -y $y -plot]

        # Wait for plot to be drawn
        update idletasks
        after 500

        # Export to PNG
        set outfile [file join $test_output_dir "test1_basic.png"]
        if {[catch {
            ::CanvasPNG::export_multiplot $plot $outfile
            puts "SUCCESS: Exported to $outfile"
        } err]} {
            puts "FAILED: $err"
        }

        # Don't close - leave it open for inspection
        return $plot
    }

    #---------------------------------------------------------------------------
    # Test 2: Multi-dataset plot
    #---------------------------------------------------------------------------
    proc test_multiplot_multiseries {} {
        variable test_output_dir
        puts "\n=== Test 2: Multi-Series Plot Export ==="

        set x {}
        set y1 {}
        set y2 {}
        set y3 {}
        for {set i 0} {$i <= 50} {incr i} {
            lappend x $i
            lappend y1 [expr {$i * 2}]
            lappend y2 [expr {$i * $i / 25.0}]
            lappend y3 [expr {100 - $i}]
        }

        # Create multiplot with multiple datasets
        set plot [multiplot -title "Multi-Series Test" \
                           -xlabel "X Axis" \
                           -ylabel "Y Axis" \
                           -lines -linewidth 2]

        $plot add $x $y1 -legend "Linear" -linecolor red -plot
        $plot add $x $y2 -legend "Quadratic" -linecolor blue -plot
        $plot add $x $y3 -legend "Decreasing" -linecolor green -plot

        update idletasks
        after 500

        set outfile [file join $test_output_dir "test2_multiseries.png"]
        if {[catch {
            ::CanvasPNG::export_multiplot $plot $outfile
            puts "SUCCESS: Exported to $outfile"
        } err]} {
            puts "FAILED: $err"
        }

        return $plot
    }

    #---------------------------------------------------------------------------
    # Test 3: Scaled export (higher resolution)
    #---------------------------------------------------------------------------
    proc test_scaled_export {} {
        variable test_output_dir
        puts "\n=== Test 3: Scaled Export (2x resolution) ==="

        set x {}
        set y {}
        for {set i 0} {$i <= 30} {incr i} {
            lappend x $i
            lappend y [expr {rand() * 100}]
        }

        set plot [multiplot -title "Random Data (2x Scale)" \
                           -xlabel "Sample" \
                           -ylabel "Random Value" \
                           -lines -linewidth 1 \
                           -marker square -radius 4 \
                           -x $x -y $y -plot]

        update idletasks
        after 500

        set outfile [file join $test_output_dir "test3_scaled_2x.png"]
        if {[catch {
            ::CanvasPNG::export_multiplot $plot $outfile -scale 2
            puts "SUCCESS: Exported to $outfile (2x scale)"
        } err]} {
            puts "FAILED: $err"
        }

        return $plot
    }

    #---------------------------------------------------------------------------
    # Test 4: Simple canvas (non-multiplot)
    #---------------------------------------------------------------------------
    proc test_simple_canvas {} {
        variable test_output_dir
        puts "\n=== Test 4: Simple Canvas Export ==="

        # Create a test window with canvas
        set w .test_canvas
        catch {destroy $w}
        toplevel $w
        wm title $w "Canvas Test"

        canvas $w.c -width 400 -height 300 -bg white
        pack $w.c -fill both -expand yes

        # Draw various items
        $w.c create rectangle 50 50 150 100 -fill red -outline black
        $w.c create oval 200 50 300 150 -fill blue -outline navy
        $w.c create line 50 200 350 200 -fill black -width 3
        $w.c create line 50 150 100 250 150 150 200 250 -fill green -width 2
        $w.c create text 200 270 -text "Test Text ABC 123" -font {Helvetica 14} -fill black

        update idletasks
        after 500

        set outfile [file join $test_output_dir "test4_simple_canvas.png"]
        if {[catch {
            ::CanvasPNG::export $w.c $outfile
            puts "SUCCESS: Exported to $outfile"
        } err]} {
            puts "FAILED: $err"
        }

        return $w
    }

    #---------------------------------------------------------------------------
    # Test 5: Dashed lines
    #---------------------------------------------------------------------------
    proc test_dashed_lines {} {
        variable test_output_dir
        puts "\n=== Test 5: Dashed Lines ==="

        set w .test_dashed
        catch {destroy $w}
        toplevel $w
        wm title $w "Dashed Lines Test"

        canvas $w.c -width 400 -height 200 -bg white
        pack $w.c -fill both -expand yes

        $w.c create line 50 30 350 30 -fill black -width 2 -dash "-"
        $w.c create text 380 30 -text "dash -" -anchor w

        $w.c create line 50 60 350 60 -fill red -width 2 -dash "."
        $w.c create text 380 60 -text "dash ." -anchor w

        $w.c create line 50 90 350 90 -fill blue -width 2 -dash ","
        $w.c create text 380 90 -text "dash ," -anchor w

        $w.c create line 50 120 350 120 -fill green -width 2 -dash "_"
        $w.c create text 380 120 -text "dash _" -anchor w

        $w.c create line 50 150 350 150 -fill purple -width 3
        $w.c create text 380 150 -text "solid" -anchor w

        update idletasks
        after 500

        set outfile [file join $test_output_dir "test5_dashed.png"]
        if {[catch {
            ::CanvasPNG::export $w.c $outfile -width 450 -height 200
            puts "SUCCESS: Exported to $outfile"
        } err]} {
            puts "FAILED: $err"
        }

        return $w
    }

    #---------------------------------------------------------------------------
    # Run all tests
    #---------------------------------------------------------------------------
    proc run_all_tests {} {
        init

        puts "========================================"
        puts "Canvas to PNG Export Tests"
        puts "========================================"

        set results {}

        # Test 1
        if {[catch {test_multiplot_basic} plot1]} {
            lappend results "Test 1: FAILED - $plot1"
        } else {
            lappend results "Test 1: PASSED"
        }

        # Test 2
        if {[catch {test_multiplot_multiseries} plot2]} {
            lappend results "Test 2: FAILED - $plot2"
        } else {
            lappend results "Test 2: PASSED"
        }

        # Test 3
        if {[catch {test_scaled_export} plot3]} {
            lappend results "Test 3: FAILED - $plot3"
        } else {
            lappend results "Test 3: PASSED"
        }

        # Test 4
        if {[catch {test_simple_canvas} win4]} {
            lappend results "Test 4: FAILED - $win4"
        } else {
            lappend results "Test 4: PASSED"
        }

        # Test 5
        if {[catch {test_dashed_lines} win5]} {
            lappend results "Test 5: FAILED - $win5"
        } else {
            lappend results "Test 5: PASSED"
        }

        puts "\n========================================"
        puts "Test Results:"
        puts "========================================"
        foreach r $results {
            puts "  $r"
        }
        puts "========================================"
        puts "Output files in: [set test_output_dir]"
        puts "========================================"
    }

    #---------------------------------------------------------------------------
    # Quick test for existing multiplot
    #---------------------------------------------------------------------------
    proc export_existing {plothandle filename args} {
        puts "Exporting existing multiplot to $filename..."
        eval ::CanvasPNG::export_multiplot $plothandle $filename $args
        puts "Done!"
    }
}

# Auto-run message
puts "Canvas PNG Test Module Loaded"
puts "Commands:"
puts "  test_canvas_png::run_all_tests     - Run all tests"
puts "  test_canvas_png::test_simple_canvas - Test basic canvas"
puts "  test_canvas_png::test_multiplot_basic - Test multiplot export"
puts ""
puts "To export an existing multiplot:"
puts "  test_canvas_png::export_existing \$plothandle \"output.png\""
