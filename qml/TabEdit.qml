import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import Qt.labs.folderlistmodel

Item {
    id: root

    property string editFolderPath: ""
    property string previewFileUrl: ""
    property var selectedFiles: ({})
    property color selectedBorderColor: "#D4AF37" // Благородный золотой по умолчанию

    function getCheckedFileNames() {
        let list = []
        for (var i = 0; i < folderModel.count; i++) {
            let name = folderModel.get(i, "fileName")
            if (root.selectedFiles[name] !== false) {
                list.push(name)
            }
        }
        return list
    }

    function selectAll(state) {
        let updated = {}
        for (var i = 0; i < folderModel.count; i++) {
            updated[folderModel.get(i, "fileName")] = state
        }
        root.selectedFiles = updated
    }

    FolderListModel {
        id: folderModel
        folder: root.editFolderPath !== "" ? "file:///" + root.editFolderPath : ""
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.bmp"]
        showDirs: false
        onCountChanged: {
            let initMap = {}
            for (var i = 0; i < count; i++) {
                initMap[get(i, "fileName")] = true
            }
            root.selectedFiles = initMap
            if (count > 0 && root.previewFileUrl === "") {
                root.previewFileUrl = get(0, "fileUrl")
            }
        }
    }

    FolderDialog {
        id: editFolderDialog
        title: qsTr("Выберите папку со спрайтами для правки")
        onSelectedFolderChanged: {
            let rawPath = editFolderDialog.selectedFolder.toString()
            let cleanPath = rawPath.startsWith(
                    "file:///") ? rawPath.replace("file:///",
                                                  "") : rawPath.replace(
                                      "file:", "")
            root.previewFileUrl = ""
            root.editFolderPath = decodeURIComponent(cleanPath)
        }
    }

    ColorDialog {
        id: borderColorDialog
        title: qsTr("Выберите цвет рамки")
        selectedColor: root.selectedBorderColor
        onAccepted: {
            root.selectedBorderColor = selectedColor
            previewCanvas.requestPaint()
        }
    }

    Connections {
        target: imageProcessor
        enabled: typeof imageProcessor !== "undefined"
                 && imageProcessor !== null

        function onLastProcessedPathChanged() {
            if (imageProcessor.lastProcessedPath !== "") {
                root.previewFileUrl = ""
                root.editFolderPath = imageProcessor.lastProcessedPath
            }
        }

        function onProcessingFinished(totalProcessed, message) {
            applyBtn.text = qsTr("ПРИМЕНИТЬ КО ВСЕМ ВЫБРАННЫМ")
            let tmp = root.previewFileUrl
            root.previewFileUrl = ""
            root.previewFileUrl = tmp
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        // ВЕРХНЯЯ ПАНЕЛЬ: Выбор папки
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            TextField {
                Layout.fillWidth: true
                text: root.editFolderPath
                placeholderText: qsTr("Выберите папку со спрайтами для постобработки...")
                readOnly: true
                font.pointSize: 10
                color: window.isDarkMode ? "#FFFFFF" : "#000000"
                background: Rectangle {
                    color: window.isDarkMode ? "#21252B" : "#FFFFFF"
                    border.color: root.editFolderPath
                                  !== "" ? "#4CAF50" : (window.isDarkMode ? "#3F444A" : "#CCCCCC")
                    radius: 4
                }
            }

            Button {
                text: qsTr("Текущая папка")
                enabled: (typeof imageProcessor !== "undefined"
                          && imageProcessor !== null)
                         && (imageProcessor.inputPath !== ""
                             || imageProcessor.lastProcessedPath !== "")
                onClicked: {
                    root.previewFileUrl = ""
                    root.editFolderPath = imageProcessor.inputPath
                            !== "" ? imageProcessor.inputPath : imageProcessor.lastProcessedPath
                }
            }

            Button {
                text: qsTr("Обзор...")
                onClicked: editFolderDialog.open()
            }
        }

        // ОСНОВНАЯ РАБОЧАЯ ОБЛАСТЬ
        SplitView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            orientation: Qt.Horizontal

            // 1. КОЛОНКА: Список файлов
            ColumnLayout {
                SplitView.preferredWidth: 230
                SplitView.minimumWidth: 160
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Button {
                        text: qsTr("☑ Все")
                        font.pointSize: 8
                        onClicked: root.selectAll(true)
                    }
                    Button {
                        text: qsTr("☐ Снять")
                        font.pointSize: 8
                        onClicked: root.selectAll(false)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: window.isDarkMode ? "#21252B" : "#F9F9F9"
                    border.color: window.isDarkMode ? "#181A1F" : "#E0E0E0"
                    radius: 4

                    ListView {
                        id: editListView
                        anchors.fill: parent
                        anchors.margins: 2
                        clip: true
                        model: folderModel

                        delegate: Rectangle {
                            width: editListView.width
                            height: 30
                            color: model.fileUrl === root.previewFileUrl ? (window.isDarkMode ? "#2C3E50" : "#E3F2FD") : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 6

                                CheckBox {
                                    checked: root.selectedFiles[model.fileName] !== false
                                    onClicked: {
                                        let copy = Object.assign(
                                                {}, root.selectedFiles)
                                        copy[model.fileName] = checked
                                        root.selectedFiles = copy
                                        root.previewFileUrl = model.fileUrl
                                    }
                                }

                                Label {
                                    text: model.fileName
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    font.pointSize: 9
                                    color: window.isDarkMode ? "#E0E0E0" : "#333333"
                                }
                            }

                            TapHandler {
                                onTapped: root.previewFileUrl = model.fileUrl
                            }
                        }
                    }
                }
            }

            // 2. КОЛОНКА: Инструменты правки
            ScrollView {
                SplitView.fillWidth: true
                SplitView.minimumWidth: 280
                clip: true

                ColumnLayout {
                    width: parent.width - 20
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    spacing: 10

                    // --- СЕКЦИЯ 1: ЗАКРУГЛЕНИЕ УГЛОВ ---
                    Label {
                        text: qsTr("1. Закругление углов")
                        font.bold: true
                        font.pointSize: 11
                        color: window.isDarkMode ? "#61AFEF" : "#0D6EFD"
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Label {
                            text: qsTr("Единицы:")
                            font.pointSize: 9
                            color: window.isDarkMode ? "#E0E0E0" : "#333333"
                        }
                        ComboBox {
                            id: radiusUnitCombo
                            Layout.fillWidth: true
                            model: [qsTr("Пиксели (px)"), qsTr(
                                    "Проценты (%) — 50% круг")]
                            currentIndex: 1
                            onCurrentIndexChanged: {
                                radiusSlider.value = currentIndex === 0 ? 12 : 15
                                previewCanvas.requestPaint()
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Slider {
                            id: radiusSlider
                            Layout.fillWidth: true
                            from: 0
                            to: radiusUnitCombo.currentIndex === 0 ? 256 : 50
                            stepSize: 1
                            value: 15
                            onValueChanged: previewCanvas.requestPaint()
                        }
                        SpinBox {
                            from: 0
                            to: radiusUnitCombo.currentIndex === 0 ? 256 : 50
                            value: radiusSlider.value
                            onValueModified: {
                                radiusSlider.value = value
                                previewCanvas.requestPaint()
                            }
                        }
                    }
                    CheckBox {
                        id: pixelEdgesCheck
                        text: qsTr("Пиксельные края (без сглаживания)")
                        checked: false
                        font.pointSize: 9
                        onCheckedChanged: previewCanvas.requestPaint()
                        contentItem: Text {
                            text: parent.text
                            font: parent.font
                            color: window.isDarkMode ? "#E0E0E0" : "#333333"
                            leftPadding: parent.indicator.width + parent.spacing
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: window.isDarkMode ? "#3E4451" : "#E0E0E0"
                    }
                    // --- СЕКЦИЯ 2: РАМКА И ОБЪЕМ ---
                    Label {
                        text: qsTr("2. Рамка иконок")
                        font.bold: true
                        font.pointSize: 11
                        color: window.isDarkMode ? "#61AFEF" : "#0D6EFD"
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Label {
                            text: qsTr("Толщина (px):")
                            font.pointSize: 9
                            color: window.isDarkMode ? "#E0E0E0" : "#333333"
                        }
                        Slider {
                            id: borderWidthSlider
                            Layout.fillWidth: true
                            from: 0
                            to: 32
                            stepSize: 1
                            value: 4
                            onValueChanged: previewCanvas.requestPaint()
                        }
                        SpinBox {
                            from: 0
                            to: 32
                            value: borderWidthSlider.value
                            onValueModified: {
                                borderWidthSlider.value = value
                                previewCanvas.requestPaint()
                            }
                        }
                    }
                    // Выбор цвета рамки + быстрая игровая палитра редкости
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        enabled: borderWidthSlider.value > 0
                        Label {
                            text: qsTr("Цвет:")
                            font.pointSize: 9
                            color: window.isDarkMode ? "#E0E0E0" : "#333333"
                        }
                        // Кнопка открытия палитры
                        Rectangle {
                            width: 28
                            height: 24
                            radius: 4
                            color: root.selectedBorderColor
                            border.color: window.isDarkMode ? "#FFFFFF" : "#333333"
                            border.width: 1
                            TapHandler {
                                onTapped: borderColorDialog.open()
                            }
                        }
                        // Быстрые пресеты (Золото, Серебро, Бронза, Редкий, Эпик, Черный)
                        Repeater {
                            model: ["#D4AF37", "#C0C0C0", "#CD7F32", "#2196F3", "#9C27B0", "#222222"]
                            Rectangle {
                                width: 20
                                height: 20
                                radius: 10
                                color: modelData
                                border.color: root.selectedBorderColor
                                              == modelData ? "#FFFFFF" : "#555555"
                                border.width: root.selectedBorderColor == modelData ? 2 : 1
                                TapHandler {
                                    onTapped: {
                                        root.selectedBorderColor = modelData
                                        previewCanvas.requestPaint()
                                    }
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        enabled: borderWidthSlider.value > 0

                        Label {
                            text: qsTr("Узор рамки:")
                            font.pointSize: 9
                            color: window.isDarkMode ? "#E0E0E0" : "#333333"
                        }

                        ComboBox {
                            id: borderStyleCombo
                            Layout.fillWidth: true
                            model: [qsTr("Плоская"), qsTr(
                                    "Выпуклая (3D градиент)"), qsTr(
                                    "Двойная с бороздой"), qsTr("Пунктирная")]
                            currentIndex: 1
                            onCurrentIndexChanged: previewCanvas.requestPaint()
                        }
                    }
                    Item {
                        Layout.fillHeight: true
                    }
                }
            }
            // 3. КОЛОНКА: Живой предпросмотр
            Rectangle {
                SplitView.preferredWidth: 230
                SplitView.minimumWidth: 160
                color: window.isDarkMode ? "#181A1F" : "#ECEFF1"
                border.color: window.isDarkMode ? "#282C34" : "#CFD8DC"
                radius: 4
                Image {
                    id: sourcePreviewImg
                    source: root.previewFileUrl
                    visible: false
                    cache: false
                    onStatusChanged: {
                        if (status === Image.Ready)
                            previewCanvas.requestPaint()
                    }
                }
                Canvas {
                    id: previewCanvas
                    anchors.fill: parent
                    anchors.margins: 12
                    visible: sourcePreviewImg.status === Image.Ready
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    function drawRoundedRectPath(ctx, x, y, w, h, r) {
                        ctx.beginPath()
                        ctx.moveTo(x + r, y)
                        ctx.lineTo(x + w - r, y)
                        ctx.quadraticCurveTo(x + w, y, x + w, y + r)
                        ctx.lineTo(x + w, y + h - r)
                        ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h)
                        ctx.lineTo(x + r, y + h)
                        ctx.quadraticCurveTo(x, y + h, x, y + h - r)
                        ctx.lineTo(x, y + r)
                        ctx.quadraticCurveTo(x, y, x + r, y)
                        ctx.closePath()
                    }
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        var cell = 10
                        for (var x = 0; x < width; x += cell) {
                            for (var y = 0; y < height; y += cell) {
                                ctx.fillStyle = ((Math.floor(
                                                      x / cell) + Math.floor(
                                                      y / cell)) % 2 === 0) ? (window.isDarkMode ? "#282C34" : "#FFFFFF") : (window.isDarkMode ? "#21252B" : "#E0E0E0")
                                ctx.fillRect(x, y, cell, cell)
                            }
                        }
                        if (sourcePreviewImg.status !== Image.Ready
                                || sourcePreviewImg.implicitWidth <= 0)
                            return
                        var imgW = sourcePreviewImg.implicitWidth
                        var imgH = sourcePreviewImg.implicitHeight
                        var scale = Math.min(width / imgW, height / imgH)
                        var drawW = imgW * scale
                        var drawH = imgH * scale
                        var drawX = (width - drawW) / 2
                        var drawY = (height - drawH) / 2
                        var r = 0
                        if (radiusUnitCombo.currentIndex === 0) {
                            r = radiusSlider.value * scale
                        } else {
                            var minSide = Math.min(drawW, drawH)
                            r = (minSide * radiusSlider.value) / 100.0
                        }
                        r = Math.min(r, drawW / 2, drawH / 2)
                        // 1. Клип и отрисовка самой иконки
                        ctx.save()
                        drawRoundedRectPath(ctx, drawX, drawY, drawW, drawH, r)
                        ctx.clip()
                        ctx.imageSmoothingEnabled = !pixelEdgesCheck.checked
                        ctx.drawImage(sourcePreviewImg, drawX, drawY,
                                      drawW, drawH)
                        // 2. Отрисовка рамки в предпросмотре
                        var bw = borderWidthSlider.value * scale
                        if (bw > 0) {
                            var halfPen = bw / 2.0
                            var bx = drawX + halfPen
                            var by = drawY + halfPen
                            var bWidth = Math.max(0, drawW - bw)
                            var bHeight = Math.max(0, drawH - bw)
                            var br = Math.max(0, r - halfPen)
                            var baseCol = root.selectedBorderColor

                            ctx.save()
                            ctx.setLineDash([])

                            if (borderStyleCombo.currentIndex === 0) {
                                // 0: Плоская
                                drawRoundedRectPath(ctx, bx, by, bWidth,
                                                    bHeight, br)
                                ctx.strokeStyle = baseCol.toString()
                                ctx.lineWidth = bw
                                ctx.stroke()
                            } else if (borderStyleCombo.currentIndex === 1) {
                                // 1: Выпуклая (3D градиент)
                                var grad = ctx.createLinearGradient(
                                            drawX, drawY, drawX + drawW,
                                            drawY + drawH)
                                grad.addColorStop(0.0,
                                                  Qt.lighter(baseCol,
                                                             1.45).toString())
                                grad.addColorStop(0.5, baseCol.toString())
                                grad.addColorStop(1.0,
                                                  Qt.darker(baseCol,
                                                            1.6).toString())

                                drawRoundedRectPath(ctx, bx, by, bWidth,
                                                    bHeight, br)
                                ctx.strokeStyle = grad
                                ctx.lineWidth = bw
                                ctx.stroke()

                                var innerInset = Math.max(1.0, bw - 1.0)
                                drawRoundedRectPath(
                                            ctx, drawX + innerInset, drawY + innerInset, Math.max(
                                                0, drawW - innerInset * 2),
                                            Math.max(0,
                                                     drawH - innerInset * 2), Math.max(
                                                0, r - innerInset))
                                ctx.strokeStyle = "rgba(0, 0, 0, 0.35)"
                                ctx.lineWidth = 1.5
                                ctx.stroke()
                            } else if (borderStyleCombo.currentIndex === 2) {
                                // 2: Двойная с бороздой
                                drawRoundedRectPath(ctx, bx, by, bWidth,
                                                    bHeight, br)
                                ctx.strokeStyle = baseCol.toString()
                                ctx.lineWidth = bw
                                ctx.stroke()

                                var grooveW = Math.max(1.5, bw * 0.3)
                                drawRoundedRectPath(ctx, bx, by, bWidth,
                                                    bHeight, br)
                                ctx.strokeStyle = "rgba(0, 0, 0, 0.55)"
                                ctx.lineWidth = grooveW
                                ctx.stroke()

                                drawRoundedRectPath(
                                            ctx, bx + 0.8, by + 0.8, Math.max(
                                                0, bWidth - 1.6), Math.max(
                                                0, bHeight - 1.6), br)
                                ctx.strokeStyle = "rgba(255, 255, 255, 0.35)"
                                ctx.lineWidth = Math.max(1.0, grooveW * 0.5)
                                ctx.stroke()
                            } else if (borderStyleCombo.currentIndex === 3) {
                                // 3: Пунктирная
                                ctx.setLineDash([bw * 2.2, bw * 1.4])
                                drawRoundedRectPath(ctx, bx, by, bWidth,
                                                    bHeight, br)
                                ctx.strokeStyle = baseCol.toString()
                                ctx.lineWidth = bw
                                ctx.stroke()
                            }
                            ctx.restore()
                        }
                        ctx.restore()
                    }
                }
                Label {
                    anchors.centerIn: parent
                    text: qsTr("Выберите папку и файл\nдля живого превью")
                    horizontalAlignment: Text.AlignHCenter
                    color: window.isDarkMode ? "#5C6370" : "#78909C"
                    font.pointSize: 9
                    visible: sourcePreviewImg.status !== Image.Ready
                }
            }
        }
        // НИЖНЯЯ КНОПКА ЗАПУСКА
        Button {
            id: applyBtn
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            text: qsTr("ПРИМЕНИТЬ КО ВСЕМ ВЫБРАННЫМ")
            font.bold: true
            font.pointSize: 11

            enabled: (typeof imageProcessor !== "undefined"
                      && imageProcessor !== null) && root.editFolderPath !== ""
                     && root.getCheckedFileNames().length > 0
                     && (imageProcessor.progress === 0
                         || imageProcessor.progress === 100)

            contentItem: Text {
                text: applyBtn.text
                font: applyBtn.font
                color: applyBtn.enabled ? "#FFFFFF" : (window.isDarkMode ? "#5C6370" : "#888888")
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                color: applyBtn.enabled ? (applyBtn.down ? "#2E7D32" : "#4CAF50") : (window.isDarkMode ? "#282C34" : "#E0E0E0")
                radius: 6
            }

            onClicked: {
                let filesToProcess = root.getCheckedFileNames()
                if (filesToProcess.length === 0)
                    return
                applyBtn.text = qsTr("ОБРАБОТКА...")
                imageProcessor.startPostProcessing(
                            root.editFolderPath, filesToProcess,
                            radiusSlider.value,
                            radiusUnitCombo.currentIndex === 1,
                            pixelEdgesCheck.checked, borderWidthSlider.value,
                            root.selectedBorderColor.toString(),
                            borderStyleCombo.currentIndex)
            }
        }
    }
}
