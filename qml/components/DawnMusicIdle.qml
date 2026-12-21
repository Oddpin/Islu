import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "DawnPalette.js" as DawnPalette

Rectangle {
    id: scene
    required property real panelOpacity
    signal openRequested()
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: scene.radius
        opacity: 0.9 * scene.panelOpacity
        gradient: Gradient {
            GradientStop { position: 0; color: DawnPalette.sky[0] }
            GradientStop { position: 0.46; color: DawnPalette.sky[1] }
            GradientStop { position: 0.77; color: DawnPalette.sky[2] }
            GradientStop { position: 1; color: DawnPalette.sky[3] }
        }
    }

    Rectangle {
        id: silhouette
        anchors.fill: parent
        radius: scene.radius
        layer.enabled: true
        visible: false
    }

    Item {
        anchors.fill: parent
        opacity: 0.28 * scene.panelOpacity
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: silhouette
        }

        Item {
            width: 336
            height: 180
            transform: Scale { xScale: scene.width / 336; yScale: scene.height / 180 }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillGradient: RadialGradient {
                        centerX: 251; centerY: 103; focalX: 251; focalY: 103; centerRadius: 135
                        GradientStop { position: 0; color: "#77dbac94" }
                        GradientStop { position: 0.48; color: "#23d9b1a4" }
                        GradientStop { position: 1; color: "#00d9b1a4" }
                    }
                    PathSvg { path: "M0 0H336V180H0Z" }
                }
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: "#645465"
                    PathSvg { path: "M0 111 C35 102 52 100 76 105 S115 115 135 111 C155 107 174 94 190 97 S221 110 241 104 Q253 100 265 102 C288 100 303 84 318 86 L336 82 V180 H0Z" }
                }
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: 0; y1: 103; x2: 0; y2: 150
                        GradientStop { position: 0; color: "#564c60" }
                        GradientStop { position: 1; color: "#736476" }
                    }
                    PathSvg { path: "M0 104 C32 106 62 120 89 120 S136 129 170 124 C219 119 245 128 270 117 S314 106 336 102 V180 H0Z" }
                }
            }

            Shape {
                width: 336; height: 180
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: 0; y1: 102; x2: 0; y2: 151
                        GradientStop { position: 0; color: "#00bbc4ca" }
                        GradientStop { position: 0.46; color: "#32bdc7d0" }
                        GradientStop { position: 0.68; color: "#429daebd" }
                        GradientStop { position: 1; color: "#009daebd" }
                    }
                    PathSvg { path: "M-16 104 Q44 102 77 113 T157 112 Q203 101 251 106 T352 101 V157 H-16Z" }
                }
                SequentialAnimation on x {
                    running: scene.visible && scene.enabled
                    loops: Animation.Infinite
                    NumberAnimation { from: -7; to: 7; duration: 8900; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 7; to: -7; duration: 8900; easing.type: Easing.InOutSine }
                }
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: 0; y1: 117; x2: 0; y2: 180
                        GradientStop { position: 0; color: "#433b49" }
                        GradientStop { position: 1; color: "#342c33" }
                    }
                    PathSvg { path: "M0 117 C53 115 85 139 130 142 S206 153 252 143 S309 126 336 127 V180 H0Z" }
                }
            }
        }
    }

    MusicIdleControls {
        anchors.fill: parent
        onOpenRequested: scene.openRequested()
    }
}
