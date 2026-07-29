################################################################################
# Heatmap Module
# Wrapper for heatmap visualization functionality
################################################################################

namespace eval ::Interactions::Heatmap {
}

################################################################################
# Heatmap Management
################################################################################

proc ::Interactions::Heatmap::draw {} {
    ::Interactions::Tabs::draw_heatmap
}

proc ::Interactions::Heatmap::clear_all {} {
    ::Interactions::Tabs::show_heatmap_placeholder
}

proc ::Interactions::Heatmap::refresh {} {
    draw
}

puts "Interactions::Heatmap module loaded"
