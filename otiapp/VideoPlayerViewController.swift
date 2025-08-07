//
//  VideoPlayerViewController.swift
//  otiapp
//
//  Created by Mikael De Geer on 2016-12-01.
//  Copyright © 2016 MDG Technology AB. All rights reserved.
//

import UIKit
import AVFoundation

class VideoPlayerViewController: UIViewController {
  
    @IBOutlet weak var topControlsView: UIView!
    @IBOutlet weak var bottomControlsView: UIView!
    
    @IBOutlet var playerView: UIView!
    @IBOutlet var scrubberBehavior: ASBPlayerScrubbing!
    @IBOutlet var playPauseButton: UIButton!
    @IBOutlet var slider: UISlider!
    
    @IBOutlet var durationLabel: UILabel!
    @IBOutlet var currentTimeLabel: UILabel!
    @IBOutlet var remainingTimeLabel: UILabel!
    @IBOutlet var playRateButton: UIButton!
    @IBOutlet var frameAdvanceBorderView: UIView!
    
    var currentPlayRate = 0.0
    var observerAdded = false
    let otiGlobalFunction = OTIGlobalFunctions()
   
    // Name of the controller from where the segue is coming from
    var segueFromController: String!
    
    var videoItem: Any!
    var videoToPlayFileName: String!
//    var videoType = VideoType.RecordedVideo
    
    var playerLayer = AVPlayerLayer()
    
    // MARK: - view life cycle
    override func viewDidLoad() {
        super.viewDidLoad()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        self.playRateButton.setTitleColor(UIColor.green, for: .normal)
        self.setupPlayer()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        if segueFromController == ViewControllerNames.VideosTable {
            topControlsView.isHidden = true
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        
        let player = self.playerLayer.player
        if self.observerAdded {
            self.playerLayer.player?.removeObserver(self, forKeyPath: KeyPaths.rate)
            self.observerAdded = false
        }
        player?.pause()
    }
    
    override var prefersStatusBarHidden: Bool {
        return false
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        
        let deviceBounds = self.view.layer.bounds
        self.playerLayer.bounds = deviceBounds
        self.playerLayer.position = CGPoint(x:deviceBounds.midX, y:deviceBounds.midY)
        self.playerLayer.videoGravity = AVLayerVideoGravity.resizeAspect
    }
    
    deinit {
        if self.observerAdded {
            self.observerAdded = false
            guard (self.playerLayer.player != nil) else {
                return
            }
            self.playerLayer.player?.removeObserver(self, forKeyPath: KeyPaths.rate)
        }
    }

    // MARK: - AVPlayer
    func setupPlayer() {
        
        let fileManager = FileManager.default
        
        if self.videoItem == nil {
            let appDelegate = UIApplication.shared.delegate as! AppDelegate
            self.videoItem = appDelegate.recordedVideos.last
        }
        
        guard let videoURL = fileManager.urlForVideoFile(videoItem: self.videoItem) else {
            self.otiGlobalFunction.simpleAlert(title: "File not found", message: "The video file to play could not be found", viewController: self)
            return
        }
        
        let player = AVPlayer(url: videoURL)
        self.playerLayer = AVPlayerLayer()
        
        let deviceBounds = self.view.layer.bounds        
        self.playerLayer.bounds = deviceBounds
        self.playerLayer.videoGravity = AVLayerVideoGravity.resizeAspect;
        self.playerLayer.position = CGPoint(x:deviceBounds.midX, y:deviceBounds.midY)
        self.playerLayer.player = player;
        self.playerView.layer.addSublayer(self.playerLayer)

        if observerAdded == false {
            player.addObserver(self, forKeyPath: KeyPaths.rate, options: .new, context: nil)
            self.observerAdded = true
        }
        
        self.scrubberBehavior.player = player
        self.scrubberBehavior.showTimeFrames = false;
        
        player.play()
    }
    
    
    // MARK: - Actions
    @IBAction func shareButtonPressed(_ sender: UIButton) {
    }
    
    @IBAction func playRateButtonPressed(_ sender: UIButton) {
        
        if sender.titleLabel?.text == "Slow Motion" {
            self.currentPlayRate = 0.25
            sender.setTitle("Normal", for: .normal)
            self.playRateButton.setTitleColor(UIColor.white, for: .normal)
            self.slider.thumbTintColor = UIColor.green
            self.slider.minimumTrackTintColor = UIColor.green
        } else {
            self.currentPlayRate = 1.0
            sender.setTitle("Slow Motion", for: .normal)
            self.playRateButton.setTitleColor(UIColor.green, for: .normal)
            self.slider.thumbTintColor = UIColor.white
            self.slider.minimumTrackTintColor = UIColor.white
        }
        
        self.playerLayer.player?.rate = Float(self.currentPlayRate)
    }
    
    // MARK: - KVO
    override func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey : Any]?, context: UnsafeMutableRawPointer?) {
        
        let player : AVPlayer = object as! AVPlayer
        if player.rate == 0.25 {
            self.slider.thumbTintColor = UIColor.green
            self.slider.minimumTrackTintColor = UIColor.green
            self.playRateButton.setTitle("Normal", for: .normal)
            self.playRateButton.setTitleColor(UIColor.white, for: .normal)
        } else {
            self.playRateButton.setTitle("Slow Motion", for: .normal)
            self.slider.thumbTintColor = UIColor.white
            self.slider.minimumTrackTintColor = UIColor.white
            self.playRateButton.setTitleColor(UIColor.green, for: .normal)
        }
        self.playPauseButton.isSelected = (player.rate != 0)
    }
    
    // MARK: - Navigation
    @IBAction func unwindSegue(_ sender: UIButton) {
        
        if segueFromController == ViewControllerNames.VideoRecorder {
            self.performSegue(withIdentifier: SegueNames.BackToVideoRecorderViewController, sender: nil)
        }
    }
    
    // MARK: - Helpers
    func setupSlider()
    {
        self.slider.setThumbImage(UIImage(named: "sliderThumb"), for: .normal)
    }
    
    
}
