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
                callback: { image, error in
                    guard error == nil else {
                        completion(
                            .failure(
                                SpotifyErrorMapper.makeError(
                                    code: SpotifyErrorCode.imageApiError,
                                    message: error?.localizedDescription ?? ""
                                )
                            )
                        )
                        return
                    }
                    guard let imageData = (image as? UIImage)?.pngData() else {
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
