import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Scope {
    id: activity

    readonly property var captureLinks: Pipewire.links.values.filter(link =>
        link.target?.type === PwNodeType.AudioInStream
        && (link.source?.type === PwNodeType.AudioSource || link.source?.type === PwNodeType.AudioDuplex))
    readonly property var captureStreams: [...new Set(captureLinks.map(link => link.target))]
    readonly property string appNames: {
        const names = new Set()
        for (const link of captureLinks) {
            if (link.state !== PwLinkState.Active)
                continue
            const stream = link.target
            const props = stream.properties
            if (String(props["stream.capture.sink"]) === "true")
                continue
            names.add(String(props["application.name"] || props["application.process.binary"]
                || stream.description || stream.name || "Unknown app"))
        }
        return [...names].sort().join(", ")
    }
    readonly property bool active: appNames.length > 0

    PwObjectTracker { objects: activity.captureLinks.concat(activity.captureStreams) }
}
