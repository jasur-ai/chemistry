################################################################################
# P3 Integration Tests: SVG Export
# Tests SVG conversion functions (canvas-independent parts)
################################################################################

source [file join [file dirname [file dirname [info script]]] test_helpers.tcl]
load_plugin_modules

# Load SVG export module
source [file join $_plugin_dir export svg_export.tcl]

puts "\n=== SVG Export Integration Tests (P3) ===\n"

################################################################################
# color_to_hex (testable without Tk canvas)
################################################################################

test svg_color_to_hex_passthrough {Hex colors pass through unchanged} -body {
    ::Interactions::Export::SVG::color_to_hex "#ff0000"
} -result "#ff0000"

test svg_color_to_hex_empty {Empty color returns none} -body {
    ::Interactions::Export::SVG::color_to_hex ""
} -result "none"

test svg_color_to_hex_short_hex {Short hex passes through} -body {
    ::Interactions::Export::SVG::color_to_hex "#abc"
} -result "#abc"

test svg_color_to_hex_named_color_fallback {Named color without winfo returns as-is} -body {
    # Without a real Tk display, winfo rgb will fail and the color is returned as-is
    set result [::Interactions::Export::SVG::color_to_hex "red"]
    # Either returns the hex equivalent or the name itself
    expr {$result eq "red" || [string match "#*" $result]}
} -result 1

################################################################################
# SVG export errors without canvas
################################################################################

test svg_export_timeline_no_canvas {Timeline SVG export errors without canvas} -body {
    catch {::Interactions::Export::SVG::export_timeline "/tmp/test.svg"} err
    string match "*canvas*" $err
} -result 1

test svg_export_heatmap_no_canvas {Heatmap SVG export errors without canvas} -body {
    catch {::Interactions::Export::SVG::export_heatmap "/tmp/test.svg"} err
    string match "*canvas*" $err
} -result 1

################################################################################
# smooth_line_to_path (pure function, no canvas needed)
################################################################################

test svg_smooth_line_empty {Smooth line with <4 coords returns empty} -body {
    ::Interactions::Export::SVG::smooth_line_to_path {10 20} "#000" 1
} -result ""

test svg_smooth_line_simple {Smooth line produces SVG path} -body {
    set path [::Interactions::Export::SVG::smooth_line_to_path {0 0 10 20 30 40} "#ff0000" 2]
    list [string match "*<path*" $path] [string match "*stroke=\"#ff0000\"*" $path] [string match "*stroke-width=\"2\"*" $path]
} -result {1 1 1}

test svg_smooth_line_moveto {Smooth line starts with M command} -body {
    set path [::Interactions::Export::SVG::smooth_line_to_path {5 10 15 20 25 30} "#000" 1]
    string match "*M 5 10*" $path
} -result 1

test svg_smooth_line_lineto {Smooth line has L commands for subsequent points} -body {
    set path [::Interactions::Export::SVG::smooth_line_to_path {5 10 15 20 25 30} "#000" 1]
    string match "*L 15 20*" $path
} -result 1

# ---- Run all tests ----
cleanupTests
