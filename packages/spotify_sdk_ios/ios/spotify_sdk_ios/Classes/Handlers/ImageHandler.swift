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
        remoteManager.withImageAPI(completion: completion) { imageAPI in
            let imageObject = ImageObject()
            imageObject.imageIdentifier = imageUri
            imageAPI.fetchImage(
                forItem: imageObject,
                with: SpotifyDtoMapper.imageSize(dimension),
                callback: RemoteManager.resultCallback(
                    errorCode: SpotifyErrorCode.imageApiError,
                    emptyMessage: "Image is empty",
                    completion: completion
                ) { (image: UIImage) in
                    guard let imageData = image.pngData() else {
                        completion(
                            .failure(
                                SpotifyErrorMapper.makeError(
                                    code: SpotifyErrorCode.imageApiError,
                                    message: "Image is empty"
                                )
                            )
                        )
                        return
                    }
                    completion(.success(FlutterStandardTypedData(bytes: imageData)))
                }
            )
        }
    }
}
