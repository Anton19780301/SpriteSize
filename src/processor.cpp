#include "processor.h"
#include <QDir>
#include <QFileInfo>
#include <QImage>
#include <QVariantMap>
#include <QUrl>
#include <QtConcurrent>
#include <QDateTime>
#include <QMetaObject>
#include <QPainter>
#include <QPainterPath>
#include <QColor>
#include <QPen>

ImageProcessor::ImageProcessor(QObject *parent) : QObject(parent) {}

void ImageProcessor::setInputPath(const QString &path) {
    if (m_inputPath != path) {
        m_inputPath = path;
        emit inputPathChanged();
        scanDirectory();
    }
}

void ImageProcessor::scanDirectory() {
    m_assetModel.clear();

    QDir dir(m_inputPath);
    if (!dir.exists()) {
        m_statusMessage = tr("Указанная папка не существует!");
        emit statusMessageChanged();
        emit assetModelChanged();
        return;
    }

    QStringList filters;
    filters << "*.png" << "*.jpg" << "*.jpeg" << "*.webp" << "*.bmp";
    QFileInfoList files = dir.entryInfoList(filters, QDir::Files);

    if (files.isEmpty()) {
        m_statusMessage = tr("Папка открыта. Поддерживаемых текстур не найдено.");
    } else {
        m_statusMessage = tr("Успешно открыто. Обнаружено текстур: %1").arg(files.size());
    }
    emit statusMessageChanged();

    for (const QFileInfo &fileInfo : files) {
        QVariantMap asset;
        asset["fileName"] = fileInfo.fileName();
        asset["fileUrl"] = QUrl::fromLocalFile(fileInfo.filePath()).toString();
        asset["checked"] = true;

        m_assetModel.append(asset);
    }

    emit assetModelChanged();
}

void ImageProcessor::toggleAssetSelection(int index, bool selected) {
    if (index >= 0 && index < m_assetModel.size()) {
        QVariantMap asset = m_assetModel[index].toMap();
        asset["checked"] = selected;
        m_assetModel[index] = asset;
    }
}

void ImageProcessor::setStatusMessage(const QString &message) {
    if (m_statusMessage != message) {
        m_statusMessage = message;
        emit statusMessageChanged();
    }
}

void ImageProcessor::setAllAssetsChecked(bool checked) {
    if (m_assetModel.isEmpty()) return;

    for (int i = 0; i < m_assetModel.size(); ++i) {
        QVariantMap asset = m_assetModel[i].toMap();
        asset["checked"] = checked;
        m_assetModel[i] = asset;
    }

    emit assetModelChanged();
}

void ImageProcessor::startProcessing(int targetWidth, int targetHeight, bool useNearestNeighbor, const QString &targetFormat) {
    m_progress = 1;
    emit progressChanged();
    m_statusMessage = tr("Запущено пакетное сжатие ассетов...");
    emit statusMessageChanged();

    QtConcurrent::run(&ImageProcessor::processTask, this, targetWidth, targetHeight, useNearestNeighbor, targetFormat, m_renameMask, m_startIndex);
}

void ImageProcessor::processTask(int targetWidth, int targetHeight, bool useNearestNeighbor, const QString &targetFormat, const QString &renameMask, int startIndex) {
    // Делаем локальные копии данных для безопасной работы в фоновом потоке
    const QString currentInputPath = m_inputPath;
    const QVariantList assetsCopy = m_assetModel;

    QDir dir(currentInputPath);
    QString timestamp = QDateTime::currentDateTime().toString("yyyyMMdd_hhmmss");
    QString backupDirName = QString("_backup_%1").arg(timestamp);

    if (!dir.exists(backupDirName)) dir.mkdir(backupDirName);
    QDir backupDir(dir.filePath(backupDirName));

    int processedCount = 0;
    int fileIndex = startIndex;
    Qt::TransformationMode mode = useNearestNeighbor ? Qt::FastTransformation : Qt::SmoothTransformation;

    for (int i = 0; i < assetsCopy.size(); ++i) {
        QVariantMap asset = assetsCopy.at(i).toMap();
        if (!asset["checked"].toBool()) continue;

        QString fileName = asset["fileName"].toString();
        QString origFilePath = dir.filePath(fileName);
        QString backupFilePath = backupDir.filePath(fileName);

        QFile::copy(origFilePath, backupFilePath);

        QImage img;
        if (img.load(backupFilePath)) {
            int finalWidth = targetWidth;
            int finalHeight = targetHeight;

            if (targetWidth < 0) {
                int percent = qAbs(targetWidth);
                finalWidth = (img.width() * percent) / 100;
                finalHeight = (img.height() * percent) / 100;

                if (finalWidth < 1) finalWidth = 1;
                if (finalHeight < 1) finalHeight = 1;
            }

            QImage scaledImg = img.scaled(finalWidth, finalHeight, Qt::IgnoreAspectRatio, mode);

            QString targetExt = (targetFormat != "ORIGINAL") ? targetFormat.toLower() : QFileInfo(fileName).suffix().toLower();
            QString saveFormat = (targetFormat != "ORIGINAL") ? targetFormat : QFileInfo(fileName).suffix().toUpper();

            QString newFileName = fileName;

            if (!renameMask.isEmpty()) {
                QString maskCopy = renameMask;
                int hashCount = maskCopy.count('#');
                if (hashCount > 0) {
                    QString numberStr = QString("%1").arg(fileIndex, hashCount, 10, QChar('0'));
                    int firstHash = maskCopy.indexOf('#');
                    maskCopy.replace(firstHash, hashCount, numberStr);
                    newFileName = maskCopy + "." + targetExt;
                } else {
                    newFileName = renameMask + QString::number(fileIndex) + "." + targetExt;
                }
                fileIndex++;
            } else if (targetFormat != "ORIGINAL") {
                newFileName = QFileInfo(fileName).baseName() + "." + targetExt;
            }

            QString finalFilePath = dir.filePath(newFileName);

            if (scaledImg.save(finalFilePath, saveFormat.toLatin1().constData(), 90)) {
                processedCount++;
                if (origFilePath != finalFilePath) {
                    QFile::remove(origFilePath);
                }
            }
        }

        int currentProgress = static_cast<int>(((i + 1) * 100) / assetsCopy.size());
        QMetaObject::invokeMethod(this, [this, currentProgress]() {
            m_progress = currentProgress;
            emit progressChanged();
        }, Qt::QueuedConnection);

        QThread::msleep(30);
    }

    // Безопасно обновляем UI и очищаем модель в главном потоке
    QMetaObject::invokeMethod(this, [this, processedCount, currentInputPath]() {
        m_progress = 100;
        emit progressChanged();

        m_statusMessage = tr("Готово! Обработано файлов: %1. Можно выбрать новую папку.").arg(processedCount);
        emit statusMessageChanged();
        emit processingFinished(processedCount, tr("Обработка успешно завершена!"));

        m_lastProcessedPath = currentInputPath;
        emit lastProcessedPathChanged();

        m_inputPath.clear();
        emit inputPathChanged();

        m_assetModel.clear();
        emit assetModelChanged();
    }, Qt::QueuedConnection);
}


void ImageProcessor::startPostProcessing(const QString &folderPath, const QStringList &fileNames, int radiusValue, bool isPercent, bool pixelArtEdges, int borderWidth, const QString &borderColor, bool borderBevel) {
    if (folderPath.isEmpty() || fileNames.isEmpty()) return;

    m_progress = 1;
    emit progressChanged();
    m_statusMessage = tr("Запущена постобработка текстур...");
    emit statusMessageChanged();

    QtConcurrent::run(&ImageProcessor::postProcessTask, this, folderPath, fileNames, radiusValue, isPercent, pixelArtEdges, borderWidth, borderColor, borderBevel);
}

void ImageProcessor::postProcessTask(const QString &folderPath, const QStringList &fileNames, int radiusValue, bool isPercent, bool pixelArtEdges, int borderWidth, const QString &borderColor, bool borderBevel) {
    QDir dir(folderPath);
    QString timestamp = QDateTime::currentDateTime().toString("yyyyMMdd_hhmmss");
    QString backupDirName = QString("_backup_edit_%1").arg(timestamp);

    if (!dir.exists(backupDirName)) dir.mkdir(backupDirName);
    QDir backupDir(dir.filePath(backupDirName));

    int processedCount = 0;

    for (int i = 0; i < fileNames.size(); ++i) {
        QString fileName = fileNames.at(i);
        QString origFilePath = dir.filePath(fileName);
        QString backupFilePath = backupDir.filePath(fileName);

        QFile::copy(origFilePath, backupFilePath);

        QImage srcImg;
        if (srcImg.load(backupFilePath)) {
            QImage formattedSrc = srcImg.convertToFormat(QImage::Format_ARGB32_Premultiplied);
            QImage resultImg(formattedSrc.size(), QImage::Format_ARGB32_Premultiplied);
            resultImg.fill(Qt::transparent);

            QPainter painter(&resultImg);
            painter.setRenderHint(QPainter::Antialiasing, !pixelArtEdges);
            painter.setRenderHint(QPainter::SmoothPixmapTransform, !pixelArtEdges);

            qreal rx = radiusValue;
            qreal ry = radiusValue;

            if (isPercent) {
                int minSide = qMin(formattedSrc.width(), formattedSrc.height());
                qreal pxRadius = (minSide * radiusValue) / 100.0;
                rx = pxRadius;
                ry = pxRadius;
            }

            QRectF imgRect(0, 0, formattedSrc.width(), formattedSrc.height());
            QPainterPath clipPath;
            clipPath.addRoundedRect(imgRect, rx, ry);

            // 1. Обрезаем по форме скругления и рисуем исходную иконку
            painter.setClipPath(clipPath);
            painter.drawImage(0, 0, formattedSrc);

            // 2. Рисуем рамку (если толщина > 0)
            if (borderWidth > 0) {
                // Смещаем прямоугольник внутрь на половину толщины пера, чтобы рамка не обрезалась краем холста
                qreal halfPen = borderWidth / 2.0;
                QRectF borderRect = imgRect.adjusted(halfPen, halfPen, -halfPen, -halfPen);
                qreal borderRx = qMax(0.0, rx - halfPen);
                qreal borderRy = qMax(0.0, ry - halfPen);

                QPen basePen(QColor(borderColor), borderWidth);
                basePen.setJoinStyle(Qt::RoundJoin);
                painter.setPen(basePen);
                painter.setBrush(Qt::NoBrush);
                painter.drawRoundedRect(borderRect, borderRx, borderRy);

                // 3. Эффект выпуклости (3D Bevel: свет сверху-слева, тень снизу-справа)
                if (borderBevel && borderWidth >= 2) {
                    qreal bevelThickness = qMax(1.0, borderWidth * 0.28);

                    // Внешний светлый блик (смещен чуть вверх и влево)
                    QPen highlightPen(QColor(255, 255, 255, 115), bevelThickness);
                    painter.setPen(highlightPen);
                    painter.drawRoundedRect(borderRect.adjusted(0.5, 0.5, 0.5, 0.5), borderRx, borderRy);

                    // Внутренняя/нижняя тень (смещена чуть вниз и вправо)
                    QPen shadowPen(QColor(0, 0, 0, 125), bevelThickness);
                    painter.setPen(shadowPen);
                    painter.drawRoundedRect(borderRect.adjusted(-0.5, -0.5, -0.5, -0.5), borderRx, borderRy);
                }
            }

            painter.end();

            QString ext = QFileInfo(fileName).suffix().toLower();
            QString targetExt = (ext == "webp") ? "webp" : "png";
            QString saveFormat = targetExt.toUpper();

            QString newFileName = QFileInfo(fileName).baseName() + "." + targetExt;
            QString finalFilePath = dir.filePath(newFileName);

            if (resultImg.save(finalFilePath, saveFormat.toLatin1().constData(), 95)) {
                processedCount++;
                if (origFilePath != finalFilePath) {
                    QFile::remove(origFilePath);
                }
            }
        }

        int currentProgress = static_cast<int>(((i + 1) * 100) / fileNames.size());
        QMetaObject::invokeMethod(this, [this, currentProgress]() {
            m_progress = currentProgress;
            emit progressChanged();
        }, Qt::QueuedConnection);

        QThread::msleep(20);
    }

    QMetaObject::invokeMethod(this, [this, processedCount]() {
        m_progress = 100;
        emit progressChanged();
        m_statusMessage = tr("Постобработка завершена! Изменено файлов: %1").arg(processedCount);
        emit statusMessageChanged();
        emit processingFinished(processedCount, tr("Постобработка успешно завершена!"));
    }, Qt::QueuedConnection);
}
