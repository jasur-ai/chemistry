################################################################################
# Plots Module
# Wrapper for timeline plot functionality
################################################################################

namespace eval ::Interactions::Plots {
}

################################################################################
# Plot Management
################################################################################

proc ::Interactions::Plots::update_timeline {} {
    ::Interactions::Tabs::update_timeline
}

proc ::Interactions::Plots::clear_all {} {
    ::Interactions::Tabs::show_timeline_placeholder
}

proc ::Interactions::Plots::refresh {} {
    update_timeline
}

puts "Interactions::Plots module loaded"
