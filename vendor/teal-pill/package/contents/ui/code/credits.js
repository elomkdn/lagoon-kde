.pragma library

function panelCredit(title, artists) {
    // Some players put the guests in the title, others in the artist field, or both.
    const credit = /\s*[([]\s*(?:feat(?:uring)?|ft)\.?\s+([^()[\]]+)[)\]]/gi;
    const suffix = /\s+(?:[-–—]\s*)?(?:feat(?:uring)?|ft)\.?\s+(.+)$/i;
    const guests = [];
    function extract(text) {
        return text.replace(credit, (_, names) => {
            guests.push(names);
            return "";
        }).replace(suffix, (_, names) => {
            guests.push(names);
            return "";
        }).trim();
    }

    const track = extract(title);
    const names = extract(artists).split(/[,;]/).map(name => name.trim()).filter(Boolean);
    const known = new Set(names.map(name => name.toLowerCase()));
    for (const group of guests) {
        for (const entry of group.split(/[,;]/)) {
            const guest = entry.trim();
            if (known.has(guest.toLowerCase())) {
                continue;
            }
            for (const name of guest.split(/\s+&\s+/)) {
                if (name && !known.has(name.toLowerCase())) {
                    names.push(name);
                    known.add(name.toLowerCase());
                }
            }
        }
    }
    return { track: track, artists: names.join(", "), text: [track, names.join(", ")].filter(Boolean).join(" · "), multiple: names.length > 1 };
}

const cache = new Map();

function matchArtists(recordings, title, artist, seconds) {
    const normalize = value => value.normalize("NFKC").trim().toLowerCase();
    let closest = Infinity;
    let names = [artist];
    for (const recording of recordings) {
        const credit = recording["artist-credit"] || [];
        const difference = Math.abs(recording.length / 1000 - seconds);
        if (normalize(recording.title) !== normalize(title) || difference > 3 || !credit.length
                || ![credit[0].name, credit[0].artist?.name].some(name => name && normalize(name) === normalize(artist))) {
            continue;
        }
        const candidates = [artist, ...credit.slice(1).map(entry => entry.name)];
        if (difference < closest || (difference === closest && candidates.length > names.length)) {
            closest = difference;
            names = candidates;
        }
    }
    return names.join(", ");
}
