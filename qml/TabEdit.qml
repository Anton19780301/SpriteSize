import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import Qt.labs.folderlistmodel

Item {
    id: root

    property string editFolderPath: ""
    property string previewFileUrl: ""
    property var selectedFiles: ({}) // Словарь выбранных файлов { "fileName": true/false }

    // Помощник для подсчета выбранных файлов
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
        anchors.margins: 25
        spacing: 15

        // ВЕРХНЯЯ ПАНЕЛЬ: Выбор папки
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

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

        // ОСНОВНАЯ РАБОЧАЯ ОБЛАСТЬ (3 колонки: Список | Настройки правки | Живое превью)
        SplitView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            orientation: Qt.Horizontal

            // 1. КОЛОНКА: Список файлов
            ColumnLayout {
                SplitView.preferredWidth: 260
                SplitView.minimumWidth: 180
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
                            height: 32
                            color: model.fileUrl === root.previewFileUrl ? (window.isDarkMode ? "#2C3E50" : "#E3F2FD") : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 8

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

            // 2. КОЛОНКА: Инструменты правки (Закругление углов)
            ScrollView {
                SplitView.fillWidth: true
                SplitView.minimumWidth: 260
                clip: true

                ColumnLayout {
                    width: parent.width - 20
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    spacing: 14

                    Label {
                        text: qsTr("Инструмент: Закругление углов")
                        font.bold: true
                        font.pointSize: 12
                        color: window.isDarkMode ? "#FFFFFF" : "#333333"
                    }

                    // Выбор способа задания радиуса
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Label {
                            text: qsTr("Единицы радиуса:")
                            font.pointSize: 10
                            color: window.isDarkMode ? "#E0E0E0" : "#333333"
                        }
                        ComboBox {
                            id: radiusUnitCombo
                            Layout.fillWidth: true
                            model: [qsTr("Пиксели (px)"), qsTr(
                                    "Проценты (%) — 50% = круг")]
                            currentIndex: 1
                            onCurrentIndexChanged: {
                                radiusSlider.value = currentIndex === 0 ? 16 : 20
                                previewCanvas.requestPaint()
                            }
                        }
                    }

                    // Слайдер + точный ввод числа
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Slider {
                            id: radiusSlider
                            Layout.fillWidth: true
                            from: 0
                            to: radiusUnitCombo.currentIndex === 0 ? 256 : 50
                            stepSize: 1
                            value: 20
                            onValueChanged: previewCanvas.requestPaint()
                        }

                        SpinBox {
                            id: radiusSpin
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
                        font.pointSize: 10
                        contentItem: Text {
                            text: parent.text
                            font: parent.font
                            color: window.isDarkMode ? "#E0E0E0" : "#333333"
                            leftPadding: parent.indicator.width + parent.spacing
                            verticalAlignment: Text.AlignVCenter
                        }
                        ToolTip.visible: hovered
                        ToolTip.text: qsTr("Отключает полупрозрачное сглаживание по краям. Подходит для пиксель-арта.")
                    }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        font.pointSize: 8
                        color: window.isDarkMode ? "#888888" : "#666666"
                        text: qsTr("Примечание: файлы JPG/BMP будут автоматически сохранены в PNG для поддержки прозрачных углов. Исходники сохранятся в папку _backup_edit.")
                    }
                    Item {
                        Layout.fillHeight: true
                    }
                }
            }
            // 3. КОЛОНКА: Живой предпросмотр скругления
            Rectangle {
                SplitView.preferredWidth: 240
                SplitView.minimumWidth: 160
                color: window.isDarkMode ? "#181A1F" : "#ECEFF1"
                border.color: window.isDarkMode ? "#282C34" : "#CFD8DC"
                radius: 4
                // Скрытый загрузчик картинки для Canvas
                Image {
                    id: sourcePreviewImg
                    source: root.previewFileUrl
                    visible: false
                    cache: false
                    onStatusChanged: {
                        if (status === Image.Ready) {
                            previewCanvas.requestPaint()
                        }
                    }
                }
                Canvas {
                    id: previewCanvas
                    anchors.fill: parent
                    anchors.margins: 12
                    visible: sourcePreviewImg.status === Image.Ready
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        // 1. Рисуем шахматный фон прозрачности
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
                        // 2. Вписываем картинку с сохранением пропорций
                        var imgW = sourcePreviewImg.implicitWidth
                        var imgH = sourcePreviewImg.implicitHeight
                        var scale = Math.min(width / imgW, height / imgH)
                        var drawW = imgW * scale
                        var drawH = imgH * scale
                        var drawX = (width - drawW) / 2
                        var drawY = (height - drawH) / 2
                        // 3. Вычисляем радиус с учетом масштаба превью
                        var r = 0
                        if (radiusUnitCombo.currentIndex === 0) {
                            // Пиксели (масштабируем пропорционально превью)
                            r = radiusSlider.value * scale
                        } else {
                            // Проценты от меньшей стороны
                            var minSide = Math.min(drawW, drawH)
                            r = (minSide * radiusSlider.value) / 100.0
                        }
                        r = Math.min(r, drawW / 2, drawH / 2)
                        // 4. Обрезаем по скругленному прямоугольнику и рисуем спрайт
                        ctx.save()
                        ctx.beginPath()
                        ctx.moveTo(drawX + r, drawY)
                        ctx.lineTo(drawX + drawW - r, drawY)
                        ctx.quadraticCurveTo(drawX + drawW, drawY,
                                             drawX + drawW, drawY + r)
                        ctx.lineTo(drawX + drawW, drawY + drawH - r)
                        ctx.quadraticCurveTo(drawX + drawW, drawY + drawH,
                                             drawX + drawW - r, drawY + drawH)
                        ctx.lineTo(drawX + r, drawY + drawH)
                        ctx.quadraticCurveTo(drawX, drawY + drawH, drawX,
                                             drawY + drawH - r)
                        ctx.lineTo(drawX, drawY + r)
                        ctx.quadraticCurveTo(drawX, drawY, drawX + r, drawY)
                        ctx.closePath()
                        ctx.clip()
                        ctx.imageSmoothingEnabled = !pixelEdgesCheck.checked
                        ctx.drawImage(sourcePreviewImg, drawX, drawY,
                                      drawW, drawH)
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
            Layout.preferredHeight: 42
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
                            pixelEdgesCheck.checked)
            }
        }
    }
}
