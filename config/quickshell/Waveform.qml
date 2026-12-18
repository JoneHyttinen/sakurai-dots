import QtQuick

// A row of small bars. With live levels (0..1, e.g. from cava) they move;
// without, they show a still pattern picked from `seed` (the track title).
Item {
    id: wave
    property var levels: []
    property string seed: ""
    property int count: 34
    property real barWidth: 4
    property color color: Theme.colors.primary
    property bool mirrored: false  // grow from the middle instead of the bottom

    readonly property real gap: count > 1 ? (width - count * barWidth) / (count - 1) : 0
    readonly property bool live: levels.length > 0

    // Same title, same shape
    readonly property var still: {
        let h = 2166136261;
        for (let i = 0; i < seed.length; i++)
            h = Math.imul(h ^ seed.charCodeAt(i), 16777619);
        const out = [];
        for (let i = 0; i < count; i++) {
            h = Math.imul(h ^ (h >>> 13), 1274126177);
            out.push(0.15 + ((h >>> 0) % 1000) / 1000 * 0.7);
        }
        return out;
    }

    function level(i) {
        if (!live)
            return still[i] ?? 0.2;
        // Resample cava's bars to ours
        const j = Math.min(levels.length - 1, Math.floor(i * levels.length / count));
        return Math.min(1, levels[j]);
    }

    implicitHeight: 20

    Repeater {
        model: wave.count
        delegate: Rectangle {
            required property int index
            x: index * (wave.barWidth + wave.gap)
            y: wave.mirrored ? (wave.height - height) / 2 : wave.height - height
            width: wave.barWidth
            height: Math.max(wave.mirrored ? 6 : 2, wave.height * wave.level(index))
            radius: wave.mirrored ? Math.min(4, wave.barWidth / 3) : 1
            color: wave.color
            opacity: wave.live ? 0.9 : 0.45
        }
    }
}
