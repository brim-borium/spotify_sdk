import Flutter
import SpotifyiOS

class ImageHandler: NSObject {
    private unowned let remoteManager: RemoteManager

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
    }

    private class ImageObject: NSObject, SPTAppRemoteImageRepresentable {
        var imageIdentifier: String = ""
    }

    func getImage(
        imageUri: String,
        dimension: ImageDimensionDto,
        completion: @escaping (Result<FlutterStandardTypedData?, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }

        let imageObject = ImageObject()
        imageObject.imageIdentifier = imageUri
        appRemote.imageAPI?.fetchImage(
            forItem: imageObject,
            with: SpotifyDtoMapper.imageSize(dimension),
            callback: { (image, error) in
                guard error == nil else {
                    completion(.failure(SpotifyErrorMapper.makeError(code: "ImageAPI Error", message: error?.localizedDescription ?? "")))
                    return
                }
                guard let imageData = (image as? UIImage)?.pngData() else {
                    completion(.failure(SpotifyErrorMapper.makeError(code: "ImageAPI Error", message: "Image is empty")))
                    return
                }
                completion(.success(FlutterStandardTypedData(bytes: imageData)))
            }
        )
    }
}
