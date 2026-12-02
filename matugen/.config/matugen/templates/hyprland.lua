return {
    active_border   = { colors = { "rgba({{colors.primary.default.hex_stripped}}ee)", "rgba({{colors.secondary.default.hex_stripped}}ee)" }, angle = 45 },
    inactive_border = "rgba({{ surfaces.border_inactive | replace: "#", "" }}aa)",
    shadow          = 0xee{{ surfaces.shadow | replace: "#", "" }},
}
