//
//  OldVideoRecorderViewController1.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-11-03.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import UIKit
import SwiftyDropbox
import Photos
import AVKit
import MobileCoreServices

class OldVideoRecorderViewController1 : UIViewController, AVCaptureFileOutputRecordingDelegate {
    
    // MARK: - Session Management
    
    private enum SessionSetupResult {
        case success
        case notAuthorized
        case configurationFailed
    }
    
    private let session = AVCaptureSession()
    
    private var isSessionRunning = false
    
    private let sessionQueue = DispatchQueue(label: "session queue", attributes: [], target: nil) // Communicate with the session and other session objects on this queue.
    
    private var setupResult: SessionSetupResult = .success
    
    @IBOutlet private weak var previewView: PreviewView!
    
    // MARK: - Recording Videos
    
    private var movieFileOutput: AVCaptureMovieFileOutput? = nil
    
    private var backgroundRecordingID: UIBackgroundTaskIdentifier? = nil
    
    @IBOutlet private weak var recordButton: UIButton!
    
    @IBAction private func toggleMovieRecording(_ sender: UIButton) {
        
        print("toggleMovieRecording")
        
        guard let movieFileOutput = self.movieFileOutput else {
            return
        }
        
        recordButton.isEnabled = false
        
        sessionQueue.async { [unowned self] in
            if !movieFileOutput.isRecording {
                if UIDevice.current.isMultitaskingSupported {
                    /*
                     Setup background task.
                     This is needed because the `capture(_:, didFinishRecordingToOutputFileAt:, fromConnections:, error:)`
                     callback is not received until AVCam returns to the foreground unless you request background execution time.
                     This also ensures that there will be time to write the file to the photo library when AVCam is backgrounded.
                     To conclude this background execution, endBackgroundTask(_:) is called in
                     `capture(_:, didFinishRecordingToOutputFileAt:, fromConnections:, error:)` after the recorded file has been saved.
                     */
                    self.backgroundRecordingID = UIApplication.shared.beginBackgroundTask(expirationHandler: nil)
                }
                
                // Update the orientation on the movie file output video connection before starting recording.
//                let movieFileOutputConnection = self.movieFileOutput?.connection(withMediaType: AVMediaTypeVideo)
//                movieFileOutputConnection?.videoOrientation = videoPreviewLayerOrientation
                
                // Start recording to a temporary file.
                let outputFileName = NSUUID().uuidString
                let outputFilePath = (NSTemporaryDirectory() as NSString).appendingPathComponent((outputFileName as NSString).appendingPathExtension("mov")!)
                movieFileOutput.startRecording(toOutputFileURL: URL(fileURLWithPath: outputFilePath), recordingDelegate: self)
            }
            else {
                movieFileOutput.stopRecording()
            }
        }
    }
    
    func capture(_ captureOutput: AVCaptureFileOutput!, didStartRecordingToOutputFileAt fileURL: URL!, fromConnections connections: [Any]!) {
        
        print("didStartRecordingToOutputFileAt")

        // Enable the Record button to let the user stop the recording.
        DispatchQueue.main.async { [unowned self] in
            self.recordButton.isEnabled = true
            self.recordButton.setTitle(NSLocalizedString("Stop", comment: "Recording button stop title"), for: [])
        }
    }
    
    func capture(_ captureOutput: AVCaptureFileOutput!, didFinishRecordingToOutputFileAt outputFileURL: URL!, fromConnections connections: [Any]!, error: Error!) {
        
        print("didFinishRecordingToOutputFileAt")
        
        func cleanup() {
            let path = outputFileURL.path
            if FileManager.default.fileExists(atPath: path) {
                do {
                    try FileManager.default.removeItem(atPath: path)
                }
                catch {
                    print("Could not remove file at url: \(outputFileURL)")
                }
            }
            
            if let currentBackgroundRecordingID = backgroundRecordingID {
                backgroundRecordingID = UIBackgroundTaskInvalid
                
                if currentBackgroundRecordingID != UIBackgroundTaskInvalid {
                    UIApplication.shared.endBackgroundTask(currentBackgroundRecordingID)
                }
            }
        }
        
        var success = true
        
        if error != nil {
            print("Movie file finishing error: \(error)")
            success = (((error as NSError).userInfo[AVErrorRecordingSuccessfullyFinishedKey] as AnyObject).boolValue)!
        }
        
        if success {
            // Check authorization status.
            PHPhotoLibrary.requestAuthorization { status in
                if status == .authorized {
                    // Save the movie file to the photo library and cleanup.
                    PHPhotoLibrary.shared().performChanges({
                        let options = PHAssetResourceCreationOptions()
                        options.shouldMoveFile = true
                        let creationRequest = PHAssetCreationRequest.forAsset()
                        creationRequest.addResource(with: .video, fileURL: outputFileURL, options: options)
                    }, completionHandler: { success, error in
                        if !success {
                            print("Could not save movie to photo library: \(error)")
                        }
                        cleanup()
                    }
                    )
                }
                else {
                    cleanup()
                }
            }
        }
        else {
            cleanup()
        }
        
        // Enable the Record button to let the user start another recording.
        DispatchQueue.main.async { [unowned self] in
            self.recordButton.isEnabled = true
            self.recordButton.setTitle(NSLocalizedString("Record", comment: "Recording button record title"), for: [])
        }
    }
    
    
    
    //=========
//    let captureSession = AVCaptureSession()
//    var videoPreviewLayer: AVCaptureVideoPreviewLayer?
    var captureDevice: AVCaptureDevice?
    
    let dbClient = DropboxClient(accessToken: "i3xae4MXWfcAAAAAAAAAqxT2_ydfb3JfF1ofX97TTE3_dIL7PxWLlOlkxVvwK2oG")
    
    // filled in later in doUpload:
    var fileHandle : FileHandle? = nil
    var videoPath = ""
    var urlOfVideo : NSURL? = nil
    var data : Data? = nil
    
    let chunkSize = 5 * 1024 * 1024  // 5 MB
    var offset = 0
    var sessionId = ""
    
    // replace this with your desired destination path:
    let destPath = "/MDG2/test2/Test1A.mp4"
    
    var photoLibrary = PHPhotoLibrary.shared()
    
//    @IBOutlet weak var pickedImage: UIImageView!
//    @IBOutlet weak var recordButton: UIButton!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view, typically from a nib.
        
        session.sessionPreset = AVCaptureSessionPresetHigh
        
        // Set up the video preview view.
        previewView.session = session

        
        let devices = AVCaptureDevice.devices()
        
        // 1
        for device in devices! {
            // 2
            if ((device as AnyObject).hasMediaType(AVMediaTypeVideo)) {
                // 3
                if((device as AnyObject).position == AVCaptureDevicePosition.back) {
                    // 4
                    captureDevice = device as? AVCaptureDevice
                    // 5
                    if captureDevice != nil {
                        startSession()
                    }
                }
            }
        }
    }
    
    func startSession() {
        
        // 1
//        var error: NSError?
//        captureSession.addInput(AVCaptureDeviceInput(device: captureDevice, error: &error))
        do {
             try self.session.addInput(AVCaptureDeviceInput(device: captureDevice))
        } catch  {
            print("Error: ")
        }
        
       
        
//        if error != nil {
//            print("Error: \(error?.localizedDescription)")
//        }
        
        // 2
        sessionQueue.async { [unowned self] in
            self.configureDevice()
        }
        
        // 3
//        videoPreviewLayer = AVCaptureVideoPreviewLayer(session: captureSession)
//        self.view.layer.addSublayer(previewView!)
//        videoPreviewLayer?.frame = self.view.layer.frame
        self.session.startRunning()
    }
    
    func configureDevice() {
        if let device = captureDevice {
            

            
            // 1
            for vFormat in captureDevice!.formats {
                
                print("for vFormat in...")
                
                // 2
                var ranges = (vFormat as AnyObject).videoSupportedFrameRateRanges as! [AVFrameRateRange]
                let frameRates = ranges[0]
                
                // 3
                if frameRates.maxFrameRate > 60 {
                    
                    print("Found high frame rate: \(frameRates.maxFrameRate)")
                    print("min frame duration: \(frameRates.minFrameDuration)")
                    print("max frame duration: \(frameRates.maxFrameDuration)")
                    
                    print("vformat: \(vFormat)")
                    
                    let cmTime120fps = CMTimeMake(1, 120)
                    
                    
                    // 4
                    do {
                        try device.lockForConfiguration()
                        device.activeFormat = vFormat as! AVCaptureDeviceFormat
                        device.activeVideoMinFrameDuration = cmTime120fps
                        device.activeVideoMaxFrameDuration = cmTime120fps
                        device.unlockForConfiguration()
                        
                        print("0 maxFrameDuration: \(device.activeVideoMaxFrameDuration)")
                        print("0 minFrameDuration: \(device.activeVideoMinFrameDuration)")

                    } catch  {
                        print("Error: ")
                    }
                }
            }
            print("active format: \(captureDevice?.activeFormat)")
            print("1 maxFrameDuration: \(device.activeVideoMaxFrameDuration)")
            print("1 minFrameDuration: \(device.activeVideoMinFrameDuration)")
        }
    }
    
    override func viewWillAppear(_ animated: Bool) {
        self.navigationController?.setNavigationBarHidden(false, animated: animated)
        
        sessionQueue.async { [unowned self] in
            let movieFileOutput = AVCaptureMovieFileOutput()
            
            if self.session.canAddOutput(movieFileOutput) {
                self.session.beginConfiguration()
                self.session.addOutput(movieFileOutput)
                self.session.sessionPreset = AVCaptureSessionPresetHigh
                if let connection = movieFileOutput.connection(withMediaType: AVMediaTypeVideo) {
                    if connection.isVideoStabilizationSupported {
                        connection.preferredVideoStabilizationMode = .auto
                    }
                }
                self.session.commitConfiguration()
                
                self.movieFileOutput = movieFileOutput
                
                DispatchQueue.main.async { [unowned self] in
                    self.recordButton.isEnabled = true
                }
            }
        }
    }
    
    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
    }

//    @IBAction func recordButtonClicked(_ sender: UIButton) {
//        if UIImagePickerController.isSourceTypeAvailable(.camera) {
//            
//            let imagePicker = UIImagePickerController()
//            imagePicker.delegate = self
//            imagePicker.sourceType = .camera;
//            imagePicker.mediaTypes = [kUTTypeMovie as String]
//            imagePicker.allowsEditing = false
//            imagePicker.showsCameraControls = true
//            imagePicker.videoQuality = .typeIFrame1280x720
//            
//            self.present(imagePicker, animated: true, completion: nil)
//        } else {
//            print("Camera unavailable!")
//        }
//    }
//    @IBAction func cameraButtonClicked(_ sender: UIButton) {
//        if UIImagePickerController.isSourceTypeAvailable(.camera) {
//            let imagePicker = UIImagePickerController()
//            imagePicker.delegate = self
//            imagePicker.sourceType = .camera;
//            imagePicker.allowsEditing = false
//            self.present(imagePicker, animated: true, completion: nil)
//        }
//    }
    
//    @IBAction func saveButtonClicked(_ sender: UIButton) {
//        
//        let imageData = UIImageJPEGRepresentation(pickedImage.image!, 0.6)
//        let compressedJPEGImage = UIImage(data: imageData!)
//        UIImageWriteToSavedPhotosAlbum(compressedJPEGImage!, nil, nil, nil)
//    }
//    
//    @IBAction func openPhotoLibraryButtonClicked(_ sender: UIButton) {
//        if UIImagePickerController.isSourceTypeAvailable(.photoLibrary) {
//            let imagePicker = UIImagePickerController()
//            imagePicker.delegate = self
//            imagePicker.sourceType = .photoLibrary;
//            imagePicker.allowsEditing = true
//            self.present(imagePicker, animated: true, completion: nil)
//        }
//    }
    
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [String : Any]) {
        
        print("imagePickerController didFinishPickingMediaWithInfo")
        
        let mediaType:AnyObject? = info[UIImagePickerControllerMediaType] as AnyObject?
        
        if let type:AnyObject = mediaType {
            if type is String {
                let stringType = type as! String
                if stringType == kUTTypeMovie as String || stringType == kUTTypeVideo as String {
                    urlOfVideo = info[UIImagePickerControllerMediaURL] as? NSURL
                    videoPath = (urlOfVideo?.absoluteString)!
                    print("urlOfVideo: \(urlOfVideo), videoPath: \(videoPath)")
//                    let videoData = NSData(contentsOf: urlOfVideo as! URL)
                    
                    // Send video to OTI Dropbox
                    self.doUpload()
                    
                    
                }
            }
        }
        // 3
        picker.dismiss(animated: true, completion: nil)
    }
    
//    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingImage image: UIImage!, editing: [NSObject : AnyObject]!) {
//        
//        print("imagePickerController didFinishPickingImage")
//        
//        pickedImage.image = image
//        self.dismiss(animated: true, completion: nil);
//    }
//
//    func saveNotice() {
//        let alertController = UIAlertController(title: "Image saved!", message: "Your picture was successfully saved.", preferredStyle: .alert)
//        let defaultAction = UIAlertAction(title: "OK", style: .default, handler: nil)
//        alertController.addAction(defaultAction)
//        present(alertController, animated: true, completion: nil)
//    }
    
    func doUpload() {
        
        // replace this with the path to the file you want to upload
        let filePath = videoPath
        print("Getting file at \(filePath) for uploading...")
        do {
            print("Starting...")
            try fileHandle = FileHandle.init(forReadingFrom: urlOfVideo! as URL)
//            fileHandle!.readInBackgroundAndNotify()
        } catch  {
            print("Error!!")
        }
        
        print("Using chunked uploading with chunk size \(chunkSize)...")
        uploadFirstChunk()
        print("After uploadFirstChunk call")
        
    }
    
    func uploadFirstChunk() {
        data = fileHandle!.readData(ofLength: chunkSize)
        let size = data!.count
        print("Have \(size) bytes to upload.")
            
        dbClient.files.uploadSessionStart(close: false, input: data!)
            .response { response, error in
                if let result = response {
                    self.sessionId = result.sessionId
                    self.offset += size
                    print("So far \(self.offset) bytes have been uploaded.")
                    self.uploadNextChunk()
                } else if let callError = error {
                    print("uploadSessionStart failed")
                    switch callError as CallError {
                    case .routeError(let error, let requestId):
                        print("RouteError[\(requestId)]: \(error)")
                    case .badInputError(let message, let requestId):
                        print("BadInputError[\(requestId)]: \(message)")
                    case .httpError(let code, let message, let requestId):
                        print("HTTPError[\(requestId)]: \(code): \(message)")
                    case .internalServerError(let code, let message, let requestId):
                        print("InternalServerError[\(requestId)]: \(code): \(message)")
//                    case .osError(let err):
//                        print("OSError: \(err)")
                    case .rateLimitError:
                        print("RateLimitError")
                        
                    default: print("Anything else")
                    }
                }
        }
    }
    
    func uploadNextChunk() {
        data = fileHandle!.readData(ofLength: chunkSize)
        let size = data!.count
        print("Have \(size) bytes to upload.")
        if size < chunkSize {
            print("Last chunk!")
            dbClient.files.uploadSessionFinish(
                cursor: Files.UploadSessionCursor(sessionId: self.sessionId, offset: UInt64(offset)),
                commit: Files.CommitInfo(path: destPath, mode: .overwrite, autorename: true, clientModified: nil, mute: false),
                input: data!)
                .response { response, error in
                    if let callError = error {
                        print("uploadSessionFinish failed")
                        switch callError as CallError {
                        case .routeError(let boxed, let requestId):
                            print("RouteError[\(requestId)]:")
                            switch boxed.unboxed as Files.UploadSessionFinishError {
                            case .path(let writeError):
                                print("Path: ")
                                switch writeError {
                                case .malformedPath(let malformedPathError):
                                    print("MalformedPath: \(malformedPathError)")
                                case .conflict(let writeConflictError):
                                    print("Conflict:")
                                    switch writeConflictError {
                                    case .file:
                                        print("File")
                                    case .fileAncestor:
                                        print("FileAncestor")
                                    case .folder:
                                        print("Folder")
                                    case .other:
                                        print("Other")
                                    }
                                case .disallowedName:
                                    print("DisallowedName")
                                case .insufficientSpace:
                                    print("InsufficientSpace")
                                case .noWritePermission:
                                    print("NoWritePermission")
                                case .other:
                                    print("Other")
                                }
                            case .lookupFailed(let uploadSessionLookupError):
                                print("LookupFailed:")
                                switch uploadSessionLookupError {
                                case .closed:
                                    print("Closed")
                                case .incorrectOffset(let uploadSessionOffsetError):
                                    print("IncorrectOffset: \(uploadSessionOffsetError)")
                                case .notFound:
                                    print("NotFound")
                                case .notClosed:
                                    print("NotFound")
                                case .other:
                                    print("Other")
                                }
                            case .tooManySharedFolderTargets:
                                print("TooManySharedFolderTargets")
                            case .other:
                                print("Other")
                            }
                        case .badInputError(let message, let requestId):
                            print("BadInputError[\(requestId)]: \(message)")
                        case .httpError(let code, let message, let requestId):
                            print("HTTPError[\(requestId)]: \(code): \(message)")
                        case .internalServerError(let code, let message, let requestId):
                            print("InternalServerError[\(requestId)]: \(code): \(message)")
//                        case .OSError(let err):
//                            print("OSError: \(err)")
                        case .rateLimitError:
                            print("RateLimitError")
                        default: print("Unknown error: \(error?.description)")
                            
                        }
                    } else if let result = response {
                        print("Done!")
                        print(result)
                    }
            }
        } else {
            dbClient.files.uploadSessionAppendV2(cursor: Files.UploadSessionCursor(sessionId: self.sessionId, offset: UInt64(offset)), input: data!)
                .response { response, error in
                    if error == nil {
                        self.offset += self.chunkSize
                        print("So far \(self.offset) bytes have been uploaded.")
                        self.uploadNextChunk()
                    } else if let callError = error {
                        print("uploadSessionAppend failed")
                        switch callError as CallError {
                        case .routeError(let boxed, let requestId):
                            print("RouteError[\(requestId)]:")
                            
                            switch boxed.unboxed as Files.UploadSessionLookupError {
                            case .closed:
                                print("Closed")
                            case .incorrectOffset(let uploadSessionOffsetError):
                                print("IncorrectOffset: \(uploadSessionOffsetError)")
                            case .notFound:
                                print("NotFound")
                            case .notClosed:
                                print("NotClosed")
                            case .other:
                                print("Other")
                            }
                        case .badInputError(let message, let requestId):
                            print("BadInputError[\(requestId)]: \(message)")
                        case .httpError(let code, let message, let requestId):
                            print("HTTPError[\(requestId)]: \(code): \(message)")
                        case .internalServerError(let code, let message, let requestId):
                            print("InternalServerError[\(requestId)]: \(code): \(message)")
//                        case .OSError(let err):
//                            print("OSError: \(err)")
                        case .rateLimitError:
                            print("RateLimitError")
                        default: print("Unknown error")
                        }
                    }
            }
        }
    }
    
    func sessionWasInterrupted(notification: NSNotification) {
        /*
         In some scenarios we want to enable the user to resume the session running.
         For example, if music playback is initiated via control center while
         using AVCam, then the user can let AVCam resume
         the session running, which will stop music playback. Note that stopping
         music playback in control center will not automatically resume the session
         running. Also note that it is not always possible to resume, see `resumeInterruptedSession(_:)`.
         */
        if let userInfoValue = notification.userInfo?[AVCaptureSessionInterruptionReasonKey] as AnyObject?, let reasonIntegerValue = userInfoValue.integerValue, let reason = AVCaptureSessionInterruptionReason(rawValue: reasonIntegerValue) {
            print("Capture session was interrupted with reason \(reason)")
            
            var showResumeButton = false
            
            if reason == AVCaptureSessionInterruptionReason.audioDeviceInUseByAnotherClient || reason == AVCaptureSessionInterruptionReason.videoDeviceInUseByAnotherClient {
                showResumeButton = true
            }
            else if reason == AVCaptureSessionInterruptionReason.videoDeviceNotAvailableWithMultipleForegroundApps {
                // Simply fade-in a label to inform the user that the camera is unavailable.
//                cameraUnavailableLabel.alpha = 0
//                cameraUnavailableLabel.isHidden = false
//                UIView.animate(withDuration: 0.25) { [unowned self] in
//                    self.cameraUnavailableLabel.alpha = 1
//              }
            }
            
            if showResumeButton {
                // Simply fade-in a button to enable the user to try to resume the session running.
//                resumeButton.alpha = 0
//                resumeButton.isHidden = false
//                UIView.animate(withDuration: 0.25) { [unowned self] in
//                    self.resumeButton.alpha = 1
//                }
            }
        }
    }
    
    func sessionInterruptionEnded(notification: NSNotification) {
        print("Capture session interruption ended")
        
//        if !resumeButton.isHidden {
//            UIView.animate(withDuration: 0.25,
//                           animations: { [unowned self] in
//                            self.resumeButton.alpha = 0
//                }, completion: { [unowned self] finished in
//                    self.resumeButton.isHidden = true
//                }
//            )
//        }
//        if !cameraUnavailableLabel.isHidden {
//            UIView.animate(withDuration: 0.25,
//                           animations: { [unowned self] in
//                            self.cameraUnavailableLabel.alpha = 0
//                }, completion: { [unowned self] finished in
//                    self.cameraUnavailableLabel.isHidden = true
//                }
//            )
//        }
    }


}


