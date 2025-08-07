//
//  VideoRecorderViewController.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-11-15.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import UIKit
import AVKit
import AVFoundation
import Photos

class VideoRecorderViewController : UIViewController {
    
    @IBOutlet weak var camPreview: UIView!
    @IBOutlet weak var thumbnail: UIButton!
    @IBOutlet weak var timeLabel: UILabel!
    @IBOutlet weak var captureButton: UIButton!
    @IBOutlet weak var recordingBlink: UIImageView!
    @IBOutlet weak var backButton: UIButton!
    @IBOutlet weak var actionButton: UIButton!
    @IBOutlet weak var savingActivityIndicator: UIActivityIndicatorView!
    @IBOutlet weak var delayTimerButton: UIButton!
    @IBOutlet var infoOverlayView: UIView!
    @IBOutlet var openInfoButton: UIButton!
    @IBOutlet var countDownSecondsLabel: UILabel!
    @IBOutlet weak var frameRateLabel: UILabel!
    
    let userDefault = UserDefaults.standard
    let appDelegate = UIApplication.shared.delegate as! AppDelegate
    let captureSession = AVCaptureSession()
    let imageOutput = AVCaptureStillImageOutput()
// For iOS 10+
//    let imageOutput = AVCapturePhotoOutput()
    let movieOutput = AVCaptureMovieFileOutput()
    let globalFunctions = OTIGlobalFunctions()
    
    var localFileName = ""
    var cameraOK = true
    var delayTimerSet = false
    var previewLayer: AVCaptureVideoPreviewLayer!
    var activeInput: AVCaptureDeviceInput!
    var outputURL: URL!
    var videoToPlayURL : URL!
    var updateTimer: Timer!
    
    lazy fileprivate var activityIndicator : CustomActivityIndicatorView = {
        let image : UIImage = UIImage(named: "oti_activity_indicator_large")!
        return CustomActivityIndicatorView(image: image)
    }()
    
    // MARK: - view life cycle
    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view, typically from a nib.
        
        self.delayTimerSet = self.userDefault.bool(forKey: UserDefaultsKey.DelayTimerSet)
        let buttonImage = UIImage(named: "delay_timer")
        self.delayTimerButton.setImage(buttonImage?.withRenderingMode(.alwaysTemplate), for: .normal)
        if self.delayTimerSet {
            self.delayTimerButton.tintColor = .green
        } else {
            self.delayTimerButton.tintColor = .white
        }
        
        let videoRecorderShownOnce = userDefault.bool(forKey: UserDefaultsKey.VideoRecorderShownOnce)
        if videoRecorderShownOnce {
            self.infoOverlayView.isHidden = true
        } else {
            self.infoOverlayView.isHidden = false
            userDefault.set(true, forKey: UserDefaultsKey.VideoRecorderShownOnce)
            userDefault.synchronize()
        }

        self.addLoadingIndicator()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        if self.infoOverlayView.isHidden == false {
            self.openInfoButton.isHidden = true
        }
        
        if setupSession() == Status.CameraAndMicrophoneEnabled {
            setupPreview()
            configureDevice()
        } else if setupSession() == Status.CameraNotEnabled {
            self.notEnabled(status: Status.CameraNotEnabled)
        } else if setupSession() == Status.MicrophoneNotEnabled {
            self.notEnabled(status: Status.MicrophoneNotEnabled)
        } else if setupSession() == Status.NoCamera {
            cameraOK = false
        }
        
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
        self.recordingBlink.isHidden = true
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        if cameraOK == false {
            self.noCameraAction()
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        
        self.stopRecording()
        self.stopSession()
        self.frameRateLabel.isHidden = true
    }
    
    override var prefersStatusBarHidden: Bool {
        return false
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        
        if self.previewLayer == nil {
            return
        }
        let deviceBounds = self.view.layer.bounds
        self.previewLayer.bounds = deviceBounds
        self.previewLayer.position = CGPoint(x:deviceBounds.midX, y:deviceBounds.midY)
        self.previewLayer.videoGravity = AVLayerVideoGravity.resizeAspectFill
    }
    
    // MARK: - Actions
    @IBAction func toggleRecording(_ sender: UIButton) {
        
        if movieOutput.isRecording == false {
            
            if self.delayTimerSet {
                self.startDelayTimer()
            } else {
                self.captureMovie()
            }
            
        } else {
            self.stopRecording()
        }
    }
    
    @IBAction func infoButtonPressed(_ sender: UIButton) {
        // Show info overlay
        self.openInfoButton.isHidden = true
        self.infoOverlayView.isHidden = false
    }

    @IBAction func infoOverlayButtonPressed(_ sender: UIButton) {
        // Hide info overlay
        self.openInfoButton.isHidden = false
        self.infoOverlayView.isHidden = true
    }
    
    @IBAction func thumbNailButtonPressed(_ sender: UIButton) {
        
    }
    
    @IBAction func actionButtonPressed(_ sender: UIButton) {
        let otiUpload = OTIUpload()
        otiUpload.presentUploadAlert(fileName: self.localFileName, shownFromRecordingScene: true)
    }
    
    @IBAction func backButtonPressed(_ sender: UIButton) {
        self.stopRecording()
        self.stopSession()
        self.dismiss(animated: true, completion: nil)
    }
    
    @IBAction func infoOverlayCloseTap(_ sender: UITapGestureRecognizer) {
        self.openInfoButton.isHidden = false
        self.infoOverlayView.isHidden = true
    }
    
    // MARK: - Setup session and preview
    func setupSession() -> (Status) {
        
        captureSession.sessionPreset = AVCaptureSession.Preset.high
        
        // Setup Camera
        if let camera = AVCaptureDevice.default(for: AVMediaType.video) {
            
            do {
                let input = try AVCaptureDeviceInput(device: camera)
                if captureSession.canAddInput(input) {
                    captureSession.addInput(input)
                    activeInput = input
                }
            } catch {
                return Status.CameraNotEnabled
            }
        } else {
            return Status.NoCamera
        }
        // Setup Microphone
        let microphone = AVCaptureDevice.default(for: AVMediaType.audio)
        
        do {
            let micInput = try AVCaptureDeviceInput(device: microphone!)
            if captureSession.canAddInput(micInput) {
                captureSession.addInput(micInput)
            }
        } catch {
            return Status.MicrophoneNotEnabled
        }
        
        // Still image output
        imageOutput.outputSettings = [AVVideoCodecKey : AVVideoCodecJPEG]
        /* For iOS 10+
         let stimageout = AVCapturePhotoOutput()
         let settings = AVCapturePhotoSettings()
         settings.livePhotoVideoCodecType = .jpeg
         stimageout.capturePhoto(with: settings, delegate: self)
         */
        if captureSession.canAddOutput(imageOutput) {
            captureSession.addOutput(imageOutput)
        }
        
        // Movie output
        if captureSession.canAddOutput(movieOutput) {
            captureSession.addOutput(movieOutput)
        }
        return Status.CameraAndMicrophoneEnabled
    }
    
    func setupPreview() {
        // Configure previewLayer
        let deviceBounds = self.view.layer.bounds
        self.previewLayer = AVCaptureVideoPreviewLayer(session: captureSession)
        self.previewLayer.bounds = deviceBounds
        self.previewLayer.position = CGPoint(x:deviceBounds.midX, y:deviceBounds.midY)
        self.previewLayer.videoGravity = AVLayerVideoGravity.resizeAspectFill
        self.camPreview.layer.addSublayer(self.previewLayer)
    }
    
    func stopSession() {
        if captureSession.isRunning {
            videoQueue().async {
                self.captureSession.stopRunning()
            }
        }
    }
    
    func videoQueue() -> DispatchQueue {
        return DispatchQueue.global(qos: .default)
    }
    
    // MARK: - configure device 
    func configureDevice() {
        videoQueue().async { () -> Void in
            let device = self.activeInput.device
            var bestFormat: AVCaptureDevice.Format? = nil
            var bestFrameRateRange : AVFrameRateRange? = nil
            var maxRate: Float64 = 0
            
            for vFormat in device.formats {
                for range in vFormat.videoSupportedFrameRateRanges {
                    if bestFrameRateRange != nil {
                        maxRate = bestFrameRateRange!.maxFrameRate
                    } else {
                        maxRate = 0
                    }
                    if (range as AnyObject).maxFrameRate > maxRate {
                        bestFormat = vFormat
                        bestFrameRateRange = range
                    }
                }
            }
            
            guard let bestFRRange = bestFrameRateRange, let bestF = bestFormat else {
                self.noCameraAction()
                return
            }
            
            if bestFRRange.maxFrameRate > 60 {
                self.configureFrameRate(device: device, videoFormat: bestF as AnyObject, framesPerSecond: 120)
            } else if bestFrameRateRange!.maxFrameRate > 30 {
                self.configureFrameRate(device: device, videoFormat: bestF as AnyObject, framesPerSecond: 60)
            } else {
                self.slowCameraMessage()
            }
        }
    }
    
    func configureFrameRate(device: AVCaptureDevice, videoFormat: AnyObject, framesPerSecond: Int32) {
        
        let cmTimeXXXfps = CMTimeMake(value: 1, timescale: framesPerSecond)
        do {
            try device.lockForConfiguration()
            device.activeFormat = videoFormat as! AVCaptureDevice.Format
            device.activeVideoMinFrameDuration = cmTimeXXXfps
            device.activeVideoMaxFrameDuration = cmTimeXXXfps
            if !self.captureSession.isRunning {
                self.captureSession.startRunning()
            }
            device.unlockForConfiguration()
            DispatchQueue.main.async {
                self.frameRateLabel.text = "\(framesPerSecond) fps"
                self.frameRateLabel.isHidden = false
            }
        } catch  {
            DispatchQueue.main.async {
                self.globalFunctions.simpleAlert(title: "Configuration Error", message: "Could not configure video camera.", viewController: self)
            }
        }
    }
    
    // MARK: - Delay timer
    var timer = Timer()                     // make a timer variable, but don't do anything yet
    let timeInterval:TimeInterval = 0.5     // smaller interval
    let timerEnd:TimeInterval = 0.0         // seconds to end the timer
    var timeCountDown:TimeInterval = 10.0   // counter for the timer

    @IBAction func delayTimerButtonPressed(_ sender: UIButton) {
        
        // Only allow timer button interactions if there's no recording going on and the timer is not active
        if movieOutput.isRecording == false && timer.isValid == false {
            
            let buttonImage = UIImage(named: "delay_timer")
            sender.setImage(buttonImage?.withRenderingMode(.alwaysTemplate), for: .normal)
            
            var title = "Set 10 sec Delay Timer"
            let setTimerAction = UIAlertAction(title: "Set Timer", style: .default) { (UIAlertAction) in
                sender.tintColor = .green
                self.delayTimerSet = true
                self.userDefault.set(true, forKey: UserDefaultsKey.DelayTimerSet)
                self.userDefault.synchronize()
            }
            let removeTimerAction = UIAlertAction(title: "Remove Timer", style: .destructive) { (UIAlertAction) in
                sender.tintColor = .white
                self.delayTimerSet = false
                self.userDefault.set(false, forKey: UserDefaultsKey.DelayTimerSet)
                self.userDefault.synchronize()
            }
            let cancelAction = UIAlertAction(title: "Cancel", style: .cancel, handler: nil)
            
            if self.delayTimerSet {
                title = "Remove Delay Timer?"
            }
            let delayTimerAlert = UIAlertController(title: title, message: "", preferredStyle: .alert)
            if self.delayTimerSet {
                delayTimerAlert.addAction(removeTimerAction)
            } else {
                delayTimerAlert.addAction(setTimerAction)
            }
            delayTimerAlert.addAction(cancelAction)
            self.present(delayTimerAlert, animated: true, completion: nil)
        }
    }
    
    var audioPlayer : AVAudioPlayer!
    let beepSoundPath = Bundle.main.path(forResource: "beep_tone", ofType: "mp3")
    let longBeepSoundPath = Bundle.main.path(forResource: "long_beep", ofType: "mp3")
    
    func startDelayTimer() {
        
        self.countDownSecondsLabel.text = "9"
        self.countDownSecondsLabel.isHidden = false
        
        if Constants.DelayTimerSoundsOn == true {
            
            let soundURL = URL(fileURLWithPath: self.beepSoundPath!)
            do {
                try audioPlayer = AVAudioPlayer(contentsOf: soundURL)
                audioPlayer.prepareToPlay()
            } catch {
                DispatchQueue.main.async {
                    self.globalFunctions.simpleAlert(title: "Configuration Error", message: "Could not configure audio player.", viewController: self)
                }
            }
        }
        
        timer = Timer.scheduledTimer(timeInterval: timeInterval,
                                     target: self,
                                     selector: #selector(self.timerDidEnd(timer:)),
            userInfo: nil,
            repeats: true)
    }
    
    @objc func timerDidEnd(timer:Timer){
        
       timeCountDown = timeCountDown - timeInterval
        
        // Show countDownSeconds - not here
        if timeCountDown >= 0 {
            self.countDownSecondsLabel.text = "\(Int(timeCountDown))"
        }
        
        if 0 < timeCountDown && timeCountDown < 10
        {
            self.flashLight()
        }
        
        if Constants.DelayTimerSoundsOn == true {
            
            // Play short beep last 3 secs
            if 1.0 <= timeCountDown && timeCountDown < 3 {
                self.audioPlayer.play()
            }
            
            // Play long beep
            if 0.0 < timeCountDown && timeCountDown < 1.0  {
                let soundURL = URL(fileURLWithPath: longBeepSoundPath!)
                do {
                    try audioPlayer = AVAudioPlayer(contentsOf: soundURL)
                    audioPlayer.prepareToPlay()
                    audioPlayer.play()
                } catch {
                    DispatchQueue.main.async {
                        self.globalFunctions.simpleAlert(title: "Audio Error", message: "Could not play audio.", viewController: self)
                    }
                }
            }
        }
        
        // Start loong flash
        if timeCountDown < 1.0 {
            self.flashLightOff()
            self.flashLightOn()
        }
        
        // Target time reached
        if timeCountDown == timerEnd {
            timer.invalidate()
            timeCountDown = 10
            self.countDownSecondsLabel.isHidden = true
            
            // Turn loong flash off
            self.flashLightOff()
            
            // Start recording
            self.captureMovie()
        }
    }
    
    func flashLightOn() {
        let device = AVCaptureDevice.default(for: AVMediaType.video)
        
        if (device?.hasTorch)! {
            do {
                try device?.lockForConfiguration()
                try device?.setTorchModeOn(level: 1.0)
                device?.unlockForConfiguration()
            } catch {
                DispatchQueue.main.async {
                    self.globalFunctions.simpleAlert(title: "Flash Light Error", message: "Could not use flash light.", viewController: self)
                }
            }
        }
    }
    
    func flashLightOff() {
        let device = AVCaptureDevice.default(for: AVMediaType.video)
        if (device?.hasTorch)! {
            do {
                try device?.lockForConfiguration()
                device?.torchMode = AVCaptureDevice.TorchMode.off
                device?.unlockForConfiguration()
            } catch {
                DispatchQueue.main.async {
                    self.globalFunctions.simpleAlert(title: "Flash Light Error", message: "Could not use flash light.", viewController: self)
                }
            }
        }
    }

    func flashLight() {
        let device = AVCaptureDevice.default(for: AVMediaType.video)
        if (device?.hasTorch)! {
            do {
                try device?.lockForConfiguration()
                if (device?.torchMode == AVCaptureDevice.TorchMode.on) {
                    device?.torchMode = AVCaptureDevice.TorchMode.off
                } else {
                    try device?.setTorchModeOn(level: 1.0)
                }
                device?.unlockForConfiguration()
            } catch {
                DispatchQueue.main.async {
                    self.globalFunctions.simpleAlert(title: "Flash Light Error", message: "Could not use flash light.", viewController: self)
                }
            }
        }
    }
    
     // MARK: - Movie Capture
    func captureMovie() {
        
        self.captureButton.setImage(UIImage(named:"Capture_Recording"), for: UIControl.State())
        
        guard (self.recordingBlink != nil) else {
            return
        }
        self.addOpacityAnimation(view: self.recordingBlink)
        self.recordingBlink.isHidden = false
        
        let connection = movieOutput.connection(with: AVMediaType.video)
        if (connection?.isVideoStabilizationSupported)! {
            connection?.preferredVideoStabilizationMode = AVCaptureVideoStabilizationMode.auto
        }
        
        let device = activeInput.device
        if (device.isSmoothAutoFocusSupported) {
            do {
                try device.lockForConfiguration()
                device.isSmoothAutoFocusEnabled = false
                device.unlockForConfiguration()
            } catch {
                self.globalFunctions.simpleAlert(title: "Auto Focus Error", message: "Could not configure autofocus.", viewController: self)

            }
        }
        
        outputURL = self.localFileURL()
        movieOutput.maxRecordedDuration = CMTimeMakeWithSeconds(3 * 60, preferredTimescale: 120) // Max recording time set to 3 minutes for 120 FPS
        movieOutput.startRecording(to: outputURL, recordingDelegate: self)
    }
    
    func startTimer() {
        if updateTimer != nil {
            updateTimer.invalidate()
        }
        
        updateTimer = Timer(timeInterval: 0.5,
                            target: self,
                            selector: #selector(self.updateTimeDisplay),
                            userInfo: nil,
                            repeats: true)
        
        RunLoop.main.add(updateTimer, forMode: .common)
    }
    
    @objc func updateTimeDisplay() {
        let time = UInt(CMTimeGetSeconds(movieOutput.recordedDuration))
        timeLabel.text = formattedCurrentTime(time)
    }
    
    func stopTimer() {
        updateTimer.invalidate()
        updateTimer = nil
        // Update UI
        timeLabel.text = formattedCurrentTime(UInt(0))
    }
    
    func stopRecording() {
        if movieOutput.isRecording == true {
            movieOutput.stopRecording()
        }
    }
    
    func setVideoThumbnailFromURL(_ movieURL: URL) {
        DispatchQueue.main.async { () -> Void in
            self.activityIndicator.startAnimating()
        }
        
        videoQueue().async { () -> Void in
            
            let asset = AVAsset(url: movieURL)
            let imageGenerator = AVAssetImageGenerator(asset: asset)
            imageGenerator.maximumSize = CGSize(width: 100.0, height: 0.0)
            imageGenerator.appliesPreferredTrackTransform = true
            
            do {
                let imageRef = try imageGenerator.copyCGImage(at: .zero,
                                                              actualTime: nil)
                let image = UIImage(cgImage: imageRef)
                self.setPhotoThumbnailAndUI(image)
            } catch {
                self.globalFunctions.simpleAlert(title: "Image Error", message: "Could not set thumb nail image.", viewController: self)
            }
        }
    }
    
    func setPhotoThumbnailAndUI(_ image: UIImage) {
        
        DispatchQueue.main.async { () -> Void in
            self.thumbnail.setBackgroundImage(image, for: UIControl.State())
            self.thumbnail.layer.borderColor = UIColor.white.cgColor
            self.thumbnail.layer.borderWidth = 1.0
            
            // Set UI stuff - must be done on main queuw
            self.actionButton.isHidden = false
            self.activityIndicator.stopAnimating()
            let otiUpload = OTIUpload()
            otiUpload.presentUploadAlert(fileName: self.localFileName, shownFromRecordingScene: true)
        }
    }
    
    // MARK: - Navigation
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "VideoPlayerSegue" {
            if let destinationVC = segue.destination as? VideoPlayerViewController {
                destinationVC.videoToPlayFileName = self.localFileName
                destinationVC.segueFromController = ViewControllerNames.VideoRecorder
            }
        }
    }
    
        @IBAction func backToVideoRecorderViewController(storyboard: UIStoryboardSegue){
        
    }
    
    // MARK: - Helpers
    func noCameraAction() {
        let noCameraAlert = UIAlertController(title: "Video camera error", message: "Something is wrong with your video camera. It can not record.", preferredStyle: .alert)
        let okAction = UIAlertAction(title: "OK", style: .default, handler: { (UIAlertAction) in
            // Dismiss
            self.dismiss(animated: true, completion: nil)
        })
        
        noCameraAlert.addAction(okAction)
        present(noCameraAlert, animated: true, completion: nil)
    }
    
    func notEnabled(status : Status) {
        
        var thing = "unknown"
        
        if status == Status.CameraNotEnabled {
            thing = "camera"
        } else if status == Status.MicrophoneNotEnabled {
            thing = "microphone"
        }
        
        let notEnabledAlert = UIAlertController(title: "The \(thing) is not enabled", message: "Please go to 'Settings' => 'OTI' to enable the \(thing).", preferredStyle: .alert)
        let settingsAction = UIAlertAction(title: "Settings", style: .default) { (_) -> Void in

            guard let settingsUrl = URL(string: UIApplication.openSettingsURLString) else {
                return
            }

            if UIApplication.shared.canOpenURL(settingsUrl) {
                UIApplication.shared.openURL(settingsUrl)
            }
        }
        let okAction = UIAlertAction(title: "OK", style: .default, handler: { (UIAlertAction) in
            // Dismiss
            self.dismiss(animated: true, completion: nil)
        })
        notEnabledAlert.addAction(settingsAction)
        notEnabledAlert.addAction(okAction)
        present(notEnabledAlert, animated: true, completion: nil)
    }
    
    func slowCameraMessage() {
        let slowCameraAlert = UIAlertController(title: "Slow motion not supported", message: "Your device doesn't support slow motion, i.e. it doesn't support 60 fps or higher which is needed for stroke analysis.", preferredStyle: .alert)
        let okAction = UIAlertAction(title: "OK", style: .default, handler: { (UIAlertAction) in
            // Dismiss
            self.dismiss(animated: true, completion: nil)
        })
        
        slowCameraAlert.addAction(okAction)
        present(slowCameraAlert, animated: true, completion: nil)
    }

    
    func localFileURL() -> URL? {
        
        let directory = FileManager.documentsDir()
        if directory != "" {
            localFileName = "My_recorded_video_\(globalFunctions.sequenceNumber()).mp4"
            let path = directory.appending("/\(localFileName)")
            return URL(fileURLWithPath: path)
        }
        
        return nil
    }
    
    func formattedCurrentTime(_ time: UInt) -> String {
        let minutes = time / 60
        let seconds = time % 60
        return String(format: "%i:%02i", arguments: [minutes, seconds])
    }
    
    func addOpacityAnimation(view: UIView) {
        let key = "opacity"
        let animation = CABasicAnimation(keyPath: key)
        animation.fromValue = 1.0
        animation.toValue = 0.0
        animation.duration = 0.5
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.autoreverses = true
        animation.repeatCount = .greatestFiniteMagnitude
        view.layer.add(animation, forKey: key)
    }
    
    func addLoadingIndicator () {
        self.view.addSubview(activityIndicator)
        activityIndicator.center = self.view.center
    }
}

// MARK: - Extensions
extension VideoRecorderViewController: AVCaptureFileOutputRecordingDelegate {
    
    func fileOutput(_ captureOutput: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        
        startTimer()
        
        // Disabling autolock...
        UIApplication.shared.isIdleTimerDisabled = true
    }
    
    func fileOutput(_ captureOutput: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        
        captureButton.setImage(UIImage(named: "Capture_Butt"), for: UIControl.State())
        recordingBlink.isHidden = true
        
        if error != nil && error?.localizedDescription != "Recording Stopped" {
            self.globalFunctions.simpleAlert(title: "Video Error", message: "Could not record video.", viewController: self)
        } else {
            
            if error != nil {
                if error?.localizedDescription == "Recording Stopped" {
                    globalFunctions.simpleAlert(title: "Recording Stopped", message: "180 seconds maximum time limit for recording reached.", viewController: self)
                }
            }
            
            // Create RecordedVideo instance
            let videoItem = RecordedVideo(date: Date(), fileName: self.localFileName)
            appDelegate.recordedVideos.append(videoItem)
            appDelegate.saveVideoArrays()
            
//            if (outputFileURL) != nil {
                self.videoToPlayURL = outputFileURL
                self.setVideoThumbnailFromURL(outputFileURL)
//            } else {
//                self.globalFunctions.simpleAlert(title: "Video Error", message: "Could not save video.", viewController: self)
//            }
            
            // Re-enabling autolock...
            UIApplication.shared.isIdleTimerDisabled = false
            
            stopTimer()
        }
    }
}


