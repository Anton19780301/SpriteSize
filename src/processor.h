#ifndef PROCESSOR_H
#define PROCESSOR_H

#include <QObject>
#include <QString>
#include <QVariantList>

class ImageProcessor : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString inputPath READ inputPath WRITE setInputPath NOTIFY inputPathChanged)
    Q_PROPERTY(int progress READ progress NOTIFY progressChanged)
    Q_PROPERTY(QVariantList assetModel READ assetModel NOTIFY assetModelChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusMessageChanged)
    Q_PROPERTY(QString renameMask READ renameMask WRITE setRenameMask NOTIFY renameMaskChanged)
    Q_PROPERTY(int startIndex READ startIndex WRITE setStartIndex NOTIFY startIndexChanged)
    Q_PROPERTY(QString lastProcessedPath READ lastProcessedPath NOTIFY lastProcessedPathChanged)


public:
    explicit ImageProcessor(QObject *parent = nullptr);

    QString inputPath() const { return m_inputPath; }
    void setInputPath(const QString &path);

    int progress() const { return m_progress; }
    QVariantList assetModel() const { return m_assetModel; }
    QString statusMessage() const { return m_statusMessage; }
    void setStatusMessage(const QString &message);
    QString lastProcessedPath() const { return m_lastProcessedPath; }


    Q_INVOKABLE void scanDirectory();
    Q_INVOKABLE void toggleAssetSelection(int index, bool selected);
    Q_INVOKABLE void setAllAssetsChecked(bool checked);
    Q_INVOKABLE void startProcessing(int targetWidth, int targetHeight, bool useNearestNeighbor, const QString &targetFormat);
    Q_INVOKABLE void startPostProcessing(const QString &folderPath,
                                         const QStringList &fileNames,
                                         int radiusValue,
                                         bool isPercent,
                                         bool pixelArtEdges,
                                         int borderWidth,
                                         const QString &borderColor,
                                         bool borderBevel);

    QString renameMask() const { return m_renameMask; }
    void setRenameMask(const QString &mask) {
        if (m_renameMask != mask) {
            m_renameMask = mask;
            emit renameMaskChanged();
        }
    }

    int startIndex() const { return m_startIndex; }
    void setStartIndex(int index) {
        if (m_startIndex != index) {
            m_startIndex = index;
            emit startIndexChanged();
        }
    }

signals:
    void inputPathChanged();
    void progressChanged();
    void assetModelChanged();
    void statusMessageChanged();
    void processingFinished(int totalProcessed, const QString &message);
    void renameMaskChanged();
    void startIndexChanged();
    void lastProcessedPathChanged();

private:
    //QString m_m_inputPath;
    QString m_inputPath;
    int m_progress = 0;
    QVariantList m_assetModel;
    QString m_statusMessage = "Программа готова к работе";
    QString m_renameMask = "";
    void processTask(int targetWidth, int targetHeight, bool useNearestNeighbor, const QString &targetFormat, const QString &renameMask, int startIndex);
    int m_startIndex = 0;
    QString m_lastProcessedPath;
    void postProcessTask(const QString &folderPath,
                         const QStringList &fileNames,
                         int radiusValue,
                         bool isPercent,
                         bool pixelArtEdges,
                         int borderWidth,
                         const QString &borderColor,
                         bool borderBevel);
};

#endif // PROCESSOR_H
