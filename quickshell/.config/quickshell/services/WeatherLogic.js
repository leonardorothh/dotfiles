.pragma library

// Rules for the weather location: the Open-Meteo geocoding search
// (no API key) and its answer, turned into places Settings can store.

const searchBase = "https://geocoding-api.open-meteo.com/v1/search";

// Search URL for a typed name; "" when there is nothing to search.
function searchUrl(query, count) {
    const q = String(query ?? "").trim();
    if (q.length < 2)
        return "";
    return searchBase + "?name=" + encodeURIComponent(q) + "&count=" + (count || 6) + "&format=json";
}

// "City, State, Country" without empty or repeated parts.
function placeLabel(r) {
    const parts = [];
    for (const p of [r.name, r.admin1, r.country])
        if (p && !parts.includes(p))
            parts.push(p);
    return parts.join(", ");
}

// The places in a geocoding answer: { label, city, latitude, longitude,
// timezone }. A result without coordinates is skipped; a missing timezone
// becomes "auto" (Open-Meteo picks it from the coordinates). Throws on text
// that is not JSON.
function parsePlaces(text) {
    const results = JSON.parse(text).results ?? [];
    return results.filter(r => typeof r.latitude === "number" && typeof r.longitude === "number").map(r => ({
                label: placeLabel(r),
                city: r.name ?? "",
                latitude: r.latitude,
                longitude: r.longitude,
                timezone: r.timezone || "auto"
            }));
}
